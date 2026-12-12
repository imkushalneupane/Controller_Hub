#Requires AutoHotkey v2.0

class ControllerManager {
    static StateBuffer := Buffer(16, 0)
    static ActiveSlot := 0
    static LastScanTick := 0
    static ScanIntervalMs := 3000 ; Fallback slow 3s scan when disconnected
    static hDevNotify := 0
    static PrevGuideDown := false

    ; Windows Message Constants for Hardware Device Notifications
    static WM_DEVICECHANGE := 0x0219
    static DBT_DEVICEARRIVAL := 0x8000
    static DBT_DEVICEREMOVECOMPLETE := 0x8004
    static DBT_DEVTYP_DEVICEINTERFACE := 0x00000005
    static DEVICE_NOTIFY_ALL_INTERFACE_CLASSES := 0x00000004

    static Init(hwnd := 0) {
        XInput.Init()
        this.StateBuffer := Buffer(16, 0)
        this.ActiveSlot := 0
        this.LastScanTick := 0

        ; 1. Initial detection of connected gamepad
        this.FindConnectedSlot()

        ; 2. Register for Event-Driven Device Change Notifications
        if (hwnd != 0) {
            this.RegisterDeviceNotification(hwnd)
            OnMessage(this.WM_DEVICECHANGE, ObjBindMethod(this, "OnDeviceChange"))
        }
    }

    ; Win32 RegisterDeviceNotification to receive hardware plug/unplug events
    static RegisterDeviceNotification(hwnd) {
        if (this.hDevNotify != 0)
            return

        ; DEV_BROADCAST_DEVICEINTERFACE structure (32 bytes buffer)
        structSize := 32
        buf := Buffer(structSize, 0)
        NumPut("UInt", structSize, buf, 0)                        ; dbcc_size
        NumPut("UInt", this.DBT_DEVTYP_DEVICEINTERFACE, buf, 4)   ; dbcc_devicetype (5)
        NumPut("UInt", 0, buf, 8)                                 ; dbcc_reserved

        flags := this.DEVICE_NOTIFY_ALL_INTERFACE_CLASSES

        this.hDevNotify := DllCall("user32\RegisterDeviceNotification",
            "Ptr", hwnd,
            "Ptr", buf.Ptr,
            "UInt", flags,
            "Ptr")
    }

    ; Event-driven handler: Windows notifies us when ANY USB/Bluetooth hardware is attached or detached
    static OnDeviceChange(wParam, lParam, msg, hwnd) {
        if (wParam == this.DBT_DEVICEARRIVAL) {
            ; A controller was plugged in or turned on!
            ; Schedule a 250ms check for Windows XInput driver binding
            SetTimer(ObjBindMethod(this, "OnDeviceAttachedEvent"), -250)
        }
        else if (wParam == this.DBT_DEVICEREMOVECOMPLETE) {
            ; A device was unplugged or powered down!
            SetTimer(ObjBindMethod(this, "OnDeviceDetachedEvent"), -100)
        }
        return 1
    }

    static OnDeviceAttachedEvent() {
        if (!StateManager.IsControllerConnected) {
            if (this.FindConnectedSlot()) {
                ; Awakened from Absolute Idle -> go to Normal Idle mode!
                ModeManager.SetMode("Idle")
                PollingManager.UpdateSchedule()
            }
        }
    }

    static OnDeviceDetachedEvent() {
        if (StateManager.IsControllerConnected) {
            ret := XInput.GetState(this.ActiveSlot, this.StateBuffer)
            if (ret != XInput.SUCCESS) {
                ; Confirmed disconnected -> Transition to Absolute Idle
                this.HandleDisconnection()
            }
        }
    }

    ; Locates the first connected controller slot (0-3)
    static FindConnectedSlot() {
        Loop 4 {
            slot := A_Index - 1
            ret := XInput.GetState(slot, this.StateBuffer)
            if (ret == XInput.SUCCESS) {
                this.ActiveSlot := slot
                StateManager.SetControllerConnected(true)
                return true
            }
        }
        StateManager.SetControllerConnected(false)
        return false
    }

    ; Polls the active controller.
    ; Returns:
    ;   1  = State changed (new packet processed)
    ;   0  = State unchanged (same packet number)
    ;  -1  = Controller disconnected
    static Poll(deadzone := 0.20, triggerThreshold := 30) {
        ret := XInput.GetState(this.ActiveSlot, this.StateBuffer)

        if (ret == XInput.SUCCESS) {
            if (!StateManager.IsControllerConnected) {
                StateManager.SetControllerConnected(true)
            }

            packet := NumGet(this.StateBuffer, 0, "UInt")
            if (packet == InputProcessor.PacketNumber) {
                ; State identical to previous poll - clear single-frame transition edge masks!
                InputProcessor.PressedButtons := 0
                InputProcessor.ReleasedButtons := 0
                InputProcessor.LeftTriggerPressed := false
                InputProcessor.RightTriggerPressed := false
                InputProcessor.LeftTriggerReleased := false
                InputProcessor.RightTriggerReleased := false
                return 0
            }

            ; State changed
            InputProcessor.ProcessState(this.StateBuffer, deadzone, triggerThreshold)
            if (InputProcessor.HasActiveInput) {
                StateManager.RecordControllerInput()
            }
            return 1
        }

        ; Controller disconnected
        this.HandleDisconnection()

        ; Fallback passive reconnection scan (very slow 3s timer)
        now := A_TickCount
        if (now - this.LastScanTick >= this.ScanIntervalMs) {
            this.LastScanTick := now
            if (this.FindConnectedSlot()) {
                ModeManager.SetMode("Idle")
                PollingManager.UpdateSchedule()
            }
        }

        return -1
    }

    ; Ultra-lean micro-poll strictly for Guide button in Idle Mode.
    ; Completely skips stick math, square roots, deadzones, trigger processing, and memory allocation.
    static PollGuideOnly() {
        ret := XInput.GetState(this.ActiveSlot, this.StateBuffer)

        if (ret == XInput.SUCCESS) {
            if (!StateManager.IsControllerConnected) {
                StateManager.SetControllerConnected(true)
            }

            ; Read wButtons at byte offset 4
            wButtons := NumGet(this.StateBuffer, 4, "UShort")
            isGuideDown := (wButtons & 0x0400) != 0
            return isGuideDown ? 1 : 0
        }

        this.HandleDisconnection()
        return -1
    }

    static HandleDisconnection() {
        if (StateManager.IsControllerConnected) {
            StateManager.SetControllerConnected(false)
            this.PrevGuideDown := false
            InputProcessor.Reset()
            ; Fail-safe: Switch to Absolute Idle and release synthetic keys
            ModeManager.SetMode("AbsoluteIdle")
        }
    }
}
