#Requires AutoHotkey v2.0

class StateManager {
    ; Core State Properties (Single Source of Truth)
    static CurrentMode := "AbsoluteIdle"         ; "AbsoluteIdle", "Idle", "Desktop"
    static CurrentPowerProfile := "AC"            ; "AC", "Battery"
    static IsManualPowerOverride := false         ; True if manually forced via hotkey
    static IsControllerConnected := false         ; True if an XInput gamepad is detected
    static IsRadialMenuOpen := false              ; True if Radial HUD is currently visible
    static IsSettingsOpen := false                ; True if Settings GUI is open
    static LastControllerInputTime := A_TickCount ; Timestamp of last stick/button change
    static DpadMode := "Media"                    ; "Media" (default, arrows active) or "Navigation" (clean Explorer, synthetic arrows off)

    ; Event Listeners (Array of callable functions: fn(eventType, arg1, arg2))
    static Listeners := []

    static Init() {
        this.CurrentMode := "Idle"
        this.IsManualPowerOverride := false
        this.IsRadialMenuOpen := false
        this.IsSettingsOpen := false
        this.DpadMode := "Media"
        this.LastControllerInputTime := A_TickCount
        this.DetectInitialPowerProfile()
    }

    static DetectInitialPowerProfile() {
        sps := Buffer(12, 0)
        ret := DllCall("kernel32\GetSystemPowerStatus", "Ptr", sps.Ptr, "Int")
        if (ret != 0) {
            acStatus := NumGet(sps, 0, "UChar")
            ; ACLineStatus: 0 = Battery (offline), 1 = AC (online), 255 = Unknown
            this.CurrentPowerProfile := (acStatus == 0) ? "Battery" : "AC"
        } else {
            this.CurrentPowerProfile := "AC"
        }
    }

    static RegisterListener(listenerFn) {
        if HasMethod(listenerFn)
            this.Listeners.Push(listenerFn)
    }

    static Notify(eventType, arg1 := "", arg2 := "") {
        for listener in this.Listeners {
            try {
                listener(eventType, arg1, arg2)
            }
        }
    }

    static SetMode(newMode) {
        if (newMode != "AbsoluteIdle" && newMode != "Idle" && newMode != "Desktop")
            return false

        if (newMode == this.CurrentMode)
            return false

        oldMode := this.CurrentMode
        this.CurrentMode := newMode
        this.Notify("ModeChanged", newMode, oldMode)
        return true
    }

    static SetPowerProfile(newProfile, isManual := false) {
        if (newProfile != "AC" && newProfile != "Battery")
            return false

        ; If manual override is active and this is an automatic notification, ignore it
        if (this.IsManualPowerOverride && !isManual)
            return false

        this.IsManualPowerOverride := isManual
        oldProfile := this.CurrentPowerProfile
        this.CurrentPowerProfile := newProfile

        this.Notify("PowerChanged", newProfile, isManual)
        return true
    }

    static ClearManualPowerOverride() {
        this.IsManualPowerOverride := false
        this.DetectInitialPowerProfile()
        this.Notify("PowerChanged", this.CurrentPowerProfile, false)
    }

    static SetControllerConnected(isConnected) {
        if (this.IsControllerConnected == isConnected)
            return

        this.IsControllerConnected := isConnected
        this.Notify("ControllerChanged", isConnected)
    }

    static RecordControllerInput() {
        this.LastControllerInputTime := A_TickCount
    }

    static SetRadialMenuOpen(isOpen) {
        if (this.IsRadialMenuOpen == isOpen)
            return
        this.IsRadialMenuOpen := isOpen
        this.Notify("RadialChanged", isOpen)
    }

    static SetSettingsOpen(isOpen) {
        if (this.IsSettingsOpen == isOpen)
            return
        this.IsSettingsOpen := isOpen
        this.Notify("SettingsChanged", isOpen)
    }

    static ToggleDpadMode() {
        newMode := (this.DpadMode == "Media") ? "Navigation" : "Media"
        this.DpadMode := newMode
        this.Notify("DpadModeChanged", newMode)
        return newMode
    }

    static SetDpadMode(mode) {
        if (mode != "Media" && mode != "Navigation")
            return
        if (this.DpadMode == mode)
            return
        this.DpadMode := mode
        this.Notify("DpadModeChanged", mode)
    }
}
