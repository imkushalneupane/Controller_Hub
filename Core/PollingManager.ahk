#Requires AutoHotkey v2.0

class PollingManager {
    static CurrentInterval := 0
    static PollingCallback := 0
    static IsActive := false
    static LastActiveInputTick := 0
    static IsRelaxed := false
    static HasHighResTimer := false

    static Init(callbackFn) {
        this.PollingCallback := callbackFn
        this.CurrentInterval := 0
        this.IsActive := false
        this.LastActiveInputTick := A_TickCount
        this.IsRelaxed := false
        this.HasHighResTimer := false

        ; Listen for state changes to adjust timer
        StateManager.RegisterListener(ObjBindMethod(this, "OnStateChanged"))
    }

    static Start() {
        this.UpdateSchedule()
    }

    static Stop() {
        this.DisableHighResTimer()
        if (this.PollingCallback != 0 && this.CurrentInterval > 0) {
            SetTimer(this.PollingCallback, 0)
        }
        this.CurrentInterval := 0
        this.IsActive := false
        this.IsRelaxed := false
    }

    static EnableHighResTimer() {
        if (!this.HasHighResTimer) {
            DllCall("winmm\timeBeginPeriod", "UInt", 1)
            this.HasHighResTimer := true
        }
    }

    static DisableHighResTimer() {
        if (this.HasHighResTimer) {
            DllCall("winmm\timeEndPeriod", "UInt", 1)
            this.HasHighResTimer := false
        }
    }

    static SetInterval(intervalMs) {
        if (intervalMs == this.CurrentInterval && this.IsActive)
            return

        if (this.PollingCallback == 0)
            return

        ; Turn off existing timer if running
        if (this.CurrentInterval > 0)
            SetTimer(this.PollingCallback, 0)

        this.CurrentInterval := intervalMs
        if (intervalMs > 0) {
            SetTimer(this.PollingCallback, intervalMs)
            this.IsActive := true
        } else {
            this.IsActive := false
        }
    }

    ; Evaluates current application state and power profile to pick the optimal polling rate
    static UpdateSchedule() {
        mode := StateManager.CurrentMode
        power := StateManager.CurrentPowerProfile

        ; Absolute Idle Mode (Controller disconnected) -> Turn off polling timer completely (0% CPU, true event-driven wakeup!)
        if (mode == "AbsoluteIdle" || !StateManager.IsControllerConnected) {
            this.DisableHighResTimer()
            this.Stop()
            return
        }

        if (mode == "Idle") {
            ; Idle Mode: Relaxed monitoring solely for Guide button (e.g. 100 ms)
            this.DisableHighResTimer()
            this.SetInterval(ConfigManager.IdleMs)
            this.IsRelaxed := false
        }
        else if (mode == "Desktop") {
            ; High-precision OS timer resolution (1ms) on AC Desktop mode to eliminate polling jitter
            if (power == "AC" && !this.IsRelaxed) {
                this.EnableHighResTimer()
            } else {
                this.DisableHighResTimer()
            }

            ; Desktop Mode: Target high-frequency rate or relaxed decay rate
            targetRate := (power == "AC") ? ConfigManager.AC_DesktopMs : ConfigManager.Battery_DesktopMs
            if (this.IsRelaxed) {
                this.SetInterval(ConfigManager.RelaxedDesktopMs)
            } else {
                this.SetInterval(targetRate)
            }
        }
    }

    ; Called each tick by the polling loop to determine if we should ramp up or decay down
    static CheckAdaptiveDecay(hasActiveInput) {
        ; Do not decay while Guide button multi-press sequence or Alt-Tab is active
        if (GuideButton.PressCount > 0 || InputMapper.AltTabActive)
            return

        now := A_TickCount

        if (hasActiveInput) {
            this.LastActiveInputTick := now
            if (this.IsRelaxed) {
                ; Wake up immediately upon input!
                this.IsRelaxed := false
                this.UpdateSchedule()
            }
            return
        }

        ; In Desktop Mode: if controller has been quiet for InactivityDecayMs (default 2s),
        ; decay down to relaxed rate (100ms) to conserve battery!
        if (StateManager.CurrentMode == "Desktop" && !this.IsRelaxed) {
            if (now - this.LastActiveInputTick >= ConfigManager.InactivityDecayMs) {
                this.IsRelaxed := true
                this.UpdateSchedule()
            }
        }
    }

    static OnStateChanged(eventType, arg1, arg2) {
        if (eventType == "ModeChanged" || eventType == "PowerChanged" || eventType == "ControllerChanged") {
            this.IsRelaxed := false
            this.LastActiveInputTick := A_TickCount
            this.UpdateSchedule()
        }
    }
}
