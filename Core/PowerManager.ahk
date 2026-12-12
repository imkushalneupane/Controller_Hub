#Requires AutoHotkey v2.0

class PowerManager {
    static hPowerNotify := 0
    static msgHwnd := 0
    static IsEcoQoSActive := false

    ; Windows Message Constants
    static WM_POWERBROADCAST := 0x0218
    static PBT_APMPOWERSTATUSCHANGE := 0x000A
    static PBT_APMRESUMEAUTOMATIC := 0x0012
    static PBT_APMRESUMESUSPEND := 0x0007
    static PBT_POWERSETTINGCHANGE := 0x8013

    ; GUID_ACDC_POWER_SOURCE: 5d3e4a32-e531-4705-bb01-444fb74035db
    static GUID_ACDC_POWER_SOURCE_BYTES := [
        0x32, 0x4a, 0x3e, 0x5d,
        0x31, 0xe5,
        0x05, 0x47,
        0xbb, 0x01, 0x44, 0x4f, 0xb7, 0x40, 0x35, 0xdb
    ]

    static Init(hwnd) {
        this.msgHwnd := hwnd

        ; Register for AC/DC power source change notifications
        this.RegisterPowerNotification()

        ; Listen for WM_POWERBROADCAST messages
        OnMessage(this.WM_POWERBROADCAST, ObjBindMethod(this, "OnPowerBroadcast"))

        ; Subscribe to state changes to switch EcoQoS (Efficiency Mode / E-cores)
        StateManager.RegisterListener(ObjBindMethod(this, "OnStateChanged"))
        this.UpdateEcoQoSState()
    }

    static RegisterPowerNotification() {
        if (this.msgHwnd == 0 || this.hPowerNotify != 0)
            return

        ; Build binary GUID buffer
        guidBuf := Buffer(16, 0)
        for idx, byteVal in this.GUID_ACDC_POWER_SOURCE_BYTES {
            NumPut("UChar", byteVal, guidBuf, idx - 1)
        }

        ; Register with user32
        this.hPowerNotify := DllCall("user32\RegisterPowerSettingNotification",
            "Ptr", this.msgHwnd,
            "Ptr", guidBuf.Ptr,
            "UInt", 0, ; DEVICE_NOTIFY_WINDOW_HANDLE
            "Ptr")
    }

    static UnregisterPowerNotification() {
        if (this.hPowerNotify != 0) {
            DllCall("user32\UnregisterPowerSettingNotification", "Ptr", this.hPowerNotify)
            this.hPowerNotify := 0
        }
    }

    static OnPowerBroadcast(wParam, lParam, msg, hwnd) {
        if (wParam == this.PBT_POWERSETTINGCHANGE && lParam != 0) {
            ; Check if manual override is active; do not overwrite user preference
            if (StateManager.IsManualPowerOverride)
                return 1

            ; Structure: GUID (16 bytes), DWORD DataLength (4 bytes), UCHAR Data (variable)
            ; Data offset = 20
            powerSource := NumGet(lParam, 20, "UInt")
            ; 0 = AC, 1 = Battery, 2 = Short-term battery
            newProfile := (powerSource == 0) ? "AC" : "Battery"
            StateManager.SetPowerProfile(newProfile, false)
            return 1
        }
        else if (wParam == this.PBT_APMRESUMEAUTOMATIC || wParam == this.PBT_APMRESUMESUSPEND || wParam == this.PBT_APMPOWERSTATUSCHANGE) {
            ; Re-check power source on resume or status change
            if (!StateManager.IsManualPowerOverride) {
                this.RecheckSystemPower()
            }
            return 1
        }
        return 1
    }

    static RecheckSystemPower() {
        sps := Buffer(12, 0)
        if DllCall("kernel32\GetSystemPowerStatus", "Ptr", sps.Ptr, "Int") {
            acStatus := NumGet(sps, 0, "UChar")
            newProfile := (acStatus == 0) ? "Battery" : "AC"
            StateManager.SetPowerProfile(newProfile, false)
        }
    }

    static ForceBattery() {
        StateManager.SetPowerProfile("Battery", true)
    }

    static RestoreAuto() {
        StateManager.ClearManualPowerOverride()
    }

    ; Windows 11 / 10 EcoQoS (Process Power Throttling / E-core affinity)
    static SetEcoQoS(enable) {
        if (enable == this.IsEcoQoSActive)
            return

        try {
            hProcess := DllCall("kernel32\GetCurrentProcess", "Ptr")
            buf := Buffer(12, 0)
            NumPut("UInt", 1, buf, 0) ; Version = 1
            NumPut("UInt", 1, buf, 4) ; ControlMask = PROCESS_POWER_THROTTLING_EXECUTION_SPEED (1)
            NumPut("UInt", enable ? 1 : 0, buf, 8) ; StateMask = 1 (Enable) or 0 (Disable)
            ret := DllCall("kernel32\SetProcessInformation", "Ptr", hProcess, "Int", 4, "Ptr", buf.Ptr, "UInt", 12, "Int")
            if (ret != 0) {
                this.IsEcoQoSActive := enable
            }
        }
    }

    static UpdateEcoQoSState() {
        mode := StateManager.CurrentMode
        power := StateManager.CurrentPowerProfile

        ; Enable Efficiency Mode (pin to E-cores) if in Idle mode OR on Battery power!
        ; Only unthrottle to P-cores when in active Desktop mode on AC power.
        shouldThrottle := (mode == "Idle" || mode == "AbsoluteIdle" || power == "Battery")
        this.SetEcoQoS(shouldThrottle)

        ; In Idle or Absolute Idle (gaming/standby): lower process priority so games receive 100% CPU priority.
        ; In Desktop mode: restore to Normal priority for responsive cursor handling.
        this.SetProcessPriority(mode == "Idle" || mode == "AbsoluteIdle")

        ; When entering Idle or Absolute Idle (gaming or controller off):
        ; sweep non-essential pages from physical RAM working set down to ~3-5 MB!
        if (mode == "Idle" || mode == "AbsoluteIdle") {
            this.TrimWorkingSet()
        }
    }

    static TrimWorkingSet() {
        try {
            hProcess := DllCall("kernel32\GetCurrentProcess", "Ptr")
            DllCall("psapi\EmptyWorkingSet", "Ptr", hProcess)
        }
    }

    static SetProcessPriority(isLowPriority) {
        try {
            hProcess := DllCall("kernel32\GetCurrentProcess", "Ptr")
            ; 0x4000 = BELOW_NORMAL_PRIORITY_CLASS, 0x0020 = NORMAL_PRIORITY_CLASS
            priorityClass := isLowPriority ? 0x4000 : 0x0020
            DllCall("kernel32\SetPriorityClass", "Ptr", hProcess, "UInt", priorityClass)
        }
    }

    static OnStateChanged(eventType, arg1, arg2) {
        if (eventType == "ModeChanged" || eventType == "PowerChanged") {
            this.UpdateEcoQoSState()
        }
    }
}
