#Requires AutoHotkey v2.0

class HapticManager {
    static PulseTimer := 0
    static StepTimer := 0
    static StepSequence := []
    static StepIndex := 1

    static Init() {
        this.PulseTimer := ObjBindMethod(this, "StopMotors")
        this.StepTimer := ObjBindMethod(this, "ExecuteNextStep")
    }

    ; Triggered on operating mode switches
    static PlayModeFeedback(newMode) {
        if (!StateManager.IsControllerConnected)
            return

        if (newMode == "Desktop") {
            ; Aggressive punchy snap click: Heavy kick + max sharp click
            this.PlaySinglePulse(38000, 65535, 120)
        }
        else if (newMode == "Idle") {
            ; Heavy double thump (kick-kick)
            this.PlaySequence([
                {Left: 55000, Right: 25000, Duration: 95},
                {Left: 0, Right: 0, Duration: 65},
                {Left: 65535, Right: 30000, Duration: 110}
            ])
        }
    }

    ; Workstation Lock feedback (Security confirmation)
    static PlayLockFeedback() {
        if (!StateManager.IsControllerConnected)
            return

        ; Maximum dual-motor full force buzz
        this.PlaySinglePulse(65535, 65535, 280)
    }

    ; Distinct feedback for D-Pad Mode toggle
    static PlayDpadModeFeedback(mode) {
        if (!StateManager.IsControllerConnected)
            return

        if (mode == "Media") {
            ; High-frequency crisp double tick (light & clean)
            this.PlaySequence([
                {Left: 0, Right: 50000, Duration: 55},
                {Left: 0, Right: 0, Duration: 45},
                {Left: 0, Right: 50000, Duration: 55}
            ])
        } else {
            ; Solid punchy pulse (low rumble + high click)
            this.PlaySinglePulse(38000, 24000, 110)
        }
    }

    ; Plays a single motor pulse and stops automatically via timer
    static PlaySinglePulse(leftMotor, rightMotor, durationMs) {
        this.Cancel()
        slot := ControllerManager.ActiveSlot
        XInput.SetState(slot, leftMotor, rightMotor)
        SetTimer(this.PulseTimer, -durationMs)
    }

    static Pulse(leftMotor, rightMotor, durationMs) {
        this.PlaySinglePulse(leftMotor, rightMotor, durationMs)
    }

    ; Plays a timed sequence of motor states (non-blocking)
    static PlaySequence(sequenceArray) {
        this.Cancel()
        this.StepSequence := sequenceArray
        this.StepIndex := 1
        this.ExecuteNextStep()
    }

    static ExecuteNextStep() {
        if (this.StepIndex > this.StepSequence.Length) {
            this.StopMotors()
            return
        }

        step := this.StepSequence[this.StepIndex]
        slot := ControllerManager.ActiveSlot
        XInput.SetState(slot, step.Left, step.Right)

        this.StepIndex++
        SetTimer(this.StepTimer, -step.Duration)
    }

    static StopMotors() {
        slot := ControllerManager.ActiveSlot
        XInput.SetState(slot, 0, 0)
        SetTimer(this.PulseTimer, 0)
        SetTimer(this.StepTimer, 0)
    }

    static Cancel() {
        SetTimer(this.PulseTimer, 0)
        SetTimer(this.StepTimer, 0)
        this.StepSequence := []
        this.StepIndex := 1
        slot := ControllerManager.ActiveSlot
        XInput.SetState(slot, 0, 0)
    }
}
