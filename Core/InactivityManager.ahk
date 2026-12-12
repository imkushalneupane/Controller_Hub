#Requires AutoHotkey v2.0

class InactivityManager {
    static CheckIntervalMs := 10000 ; Check once every 10 seconds
    static TimerCallback := 0
    static LastInputBuffer := Buffer(8, 0)

    static Init() {
        NumPut("UInt", 8, this.LastInputBuffer, 0)
        this.TimerCallback := ObjBindMethod(this, "CheckInactivity")

        ; Listen for mode changes to enable/disable the 10-second check
        StateManager.RegisterListener(ObjBindMethod(this, "OnStateChanged"))
        this.UpdateState()
    }

    static UpdateState() {
        if (StateManager.CurrentMode == "Desktop") {
            ; Start 10-second timer
            SetTimer(this.TimerCallback, this.CheckIntervalMs)
        } else {
            ; Turn off timer completely when in Idle to save power
            SetTimer(this.TimerCallback, 0)
        }
    }

    static CheckInactivity() {
        if (StateManager.CurrentMode != "Desktop")
            return

        ; Query Windows GetLastInputInfo
        if !DllCall("user32\GetLastInputInfo", "Ptr", this.LastInputBuffer.Ptr, "Int")
            return

        dwTime := NumGet(this.LastInputBuffer, 4, "UInt")
        osElapsedMs := (A_TickCount - dwTime) & 0xFFFFFFFF
        controllerElapsedMs := A_TickCount - StateManager.LastControllerInputTime
        elapsedMs := Min(osElapsedMs, controllerElapsedMs)

        ; Determine active timeout threshold based on power profile
        timeoutMinutes := (StateManager.CurrentPowerProfile == "AC")
            ? ConfigManager.AC_TimeoutMinutes
            : ConfigManager.Battery_TimeoutMinutes
        timeoutMs := timeoutMinutes * 60 * 1000

        if (elapsedMs >= timeoutMs) {
            ; Inactivity timeout reached! Transition to Idle Mode
            ModeManager.SetMode("Idle")
        }
    }

    static OnStateChanged(eventType, arg1, arg2) {
        if (eventType == "ModeChanged") {
            this.UpdateState()
        }
    }
}
