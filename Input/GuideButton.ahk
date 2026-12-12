#Requires AutoHotkey v2.0

class GuideButton {
    static PressCount := 0
    static WindowTimer := 0
    static WasDown := false
    static DownTick := 0
    static HandledAsHold := false

    static Init() {
        this.PressCount := 0
        this.WasDown := false
        this.DownTick := 0
        this.HandledAsHold := false
        this.WindowTimer := ObjBindMethod(this, "OnWindowExpire")
    }

    ; Process live Guide button state on every poll
    static Process(isDown) {
        now := A_TickCount

        if (isDown) {
            if (!this.WasDown) {
                ; Just transitioned to DOWN
                this.WasDown := true
                this.DownTick := now
                this.HandledAsHold := false

                ; If in Idle mode, temporarily boost poll rate to 20ms so hold timing is exact
                if (StateManager.CurrentMode == "Idle") {
                    PollingManager.SetInterval(20)
                }
            } else {
                ; Currently held DOWN
                if (!this.HandledAsHold && this.DownTick > 0) {
                    elapsed := now - this.DownTick
                    if (elapsed >= 750) { ; 750ms hold threshold (~3/4 second)
                        this.HandledAsHold := true
                        ; Cancel pending single tap timer and reset tap count
                        SetTimer(this.WindowTimer, 0)
                        this.PressCount := 0
                        PollingManager.UpdateSchedule()
                        this.ExecuteHold()
                    }
                }
            }
        } else {
            if (this.WasDown) {
                ; Just transitioned to UP (Released)
                this.WasDown := false
                if (!this.HandledAsHold && this.DownTick > 0) {
                    ; Released before 750ms -> valid tap!
                    this.PressCount++
                    if (this.PressCount >= 2) {
                        ; Double-tap confirmed!
                        SetTimer(this.WindowTimer, 0)
                        this.PressCount := 0
                        PollingManager.UpdateSchedule()
                        this.ExecuteDoublePress()
                    } else {
                        ; Single tap -> wait 240ms to see if second tap follows
                        PollingManager.SetInterval(10)
                        SetTimer(this.WindowTimer, -240)
                    }
                }
                this.DownTick := 0
                this.HandledAsHold := false
                if (StateManager.CurrentMode == "Idle" && this.PressCount == 0) {
                    PollingManager.UpdateSchedule()
                }
            }
        }
    }

    static OnWindowExpire() {
        count := this.PressCount
        this.PressCount := 0
        PollingManager.UpdateSchedule()

        if (count == 1) {
            this.ExecuteSinglePress()
        }
    }

    static ExecuteSinglePress() {
        ModeManager.ToggleIdleDesktop()
    }

    static ExecuteDoublePress() {
        HapticManager.PlayLockFeedback()
        Notifications.Show("Locking Workstation...", 1500, "00FFCC", "SECURITY // LOCK")
        DllCall("user32\LockWorkStation")
    }

    static ExecuteHold() {
        ; Snappy haptic pulse confirming Settings shortcut recognition
        HapticManager.Pulse(38000, 38000, 90)
        ; Toggle Settings & Diagnostics Window
        StateManager.SetSettingsOpen(!StateManager.IsSettingsOpen)
    }
}
