#Requires AutoHotkey v2.0

class InputProcessor {
    ; Raw State Buffers
    static PacketNumber := 0
    static LastPacketNumber := 0

    ; Button Bitmasks
    static CurrentButtons := 0
    static PreviousButtons := 0
    static PressedButtons := 0
    static ReleasedButtons := 0

    ; Triggers (0-255)
    static LeftTrigger := 0
    static RightTrigger := 0
    static PrevLeftTrigger := 0
    static PrevRightTrigger := 0
    static LeftTriggerPressed := false
    static RightTriggerPressed := false
    static LeftTriggerReleased := false
    static RightTriggerReleased := false

    ; Normalized Sticks (-1.0 to 1.0)
    static LeftStickX := 0.0
    static LeftStickY := 0.0
    static RightStickX := 0.0
    static RightStickY := 0.0

    ; Raw Stick Values
    static RawLeftX := 0
    static RawLeftY := 0
    static RawRightX := 0
    static RawRightY := 0

    ; True if user is currently moving sticks or holding buttons
    static HasActiveInput := false

    static ProcessState(stateBuffer, deadzone := 0.20, triggerThreshold := 30) {
        this.LastPacketNumber := this.PacketNumber
        this.PacketNumber := NumGet(stateBuffer, 0, "UInt")

        ; Buttons
        this.PreviousButtons := this.CurrentButtons
        this.CurrentButtons := NumGet(stateBuffer, 4, "UShort")
        this.PressedButtons := this.CurrentButtons & ~this.PreviousButtons
        this.ReleasedButtons := ~this.CurrentButtons & this.PreviousButtons

        ; Triggers
        this.PrevLeftTrigger := this.LeftTrigger
        this.PrevRightTrigger := this.RightTrigger
        this.LeftTrigger := NumGet(stateBuffer, 6, "UChar")
        this.RightTrigger := NumGet(stateBuffer, 7, "UChar")

        isLT := (this.LeftTrigger >= triggerThreshold)
        wasLT := (this.PrevLeftTrigger >= triggerThreshold)
        this.LeftTriggerPressed := (isLT && !wasLT)
        this.LeftTriggerReleased := (!isLT && wasLT)

        isRT := (this.RightTrigger >= triggerThreshold)
        wasRT := (this.PrevRightTrigger >= triggerThreshold)
        this.RightTriggerPressed := (isRT && !wasRT)
        this.RightTriggerReleased := (!isRT && wasRT)

        ; Sticks
        this.RawLeftX := NumGet(stateBuffer, 8, "Short")
        this.RawLeftY := NumGet(stateBuffer, 10, "Short")
        this.RawRightX := NumGet(stateBuffer, 12, "Short")
        this.RawRightY := NumGet(stateBuffer, 14, "Short")

        ; Apply Radial Deadzone & Normalization
        this.NormalizeStick(this.RawLeftX, this.RawLeftY, deadzone, &normLX, &normLY)
        this.LeftStickX := normLX
        this.LeftStickY := normLY

        this.NormalizeStick(this.RawRightX, this.RawRightY, deadzone, &normRX, &normRY)
        this.RightStickX := normRX
        this.RightStickY := normRY

        ; Determine if controller is actively in use
        this.HasActiveInput := (this.CurrentButtons != 0)
            || isLT || isRT
            || (this.LeftStickX != 0.0 || this.LeftStickY != 0.0)
            || (this.RightStickX != 0.0 || this.RightStickY != 0.0)
    }

    static NormalizeStick(rawX, rawY, deadzoneFraction, &outX, &outY) {
        deadzone := deadzoneFraction * 32767.0
        magnitude := Sqrt((rawX * rawX) + (rawY * rawY))

        if (magnitude <= deadzone) {
            outX := 0.0
            outY := 0.0
            return
        }

        ; Normalized magnitude scaled to 0.0 - 1.0
        normalizedMag := (magnitude - deadzone) / (32767.0 - deadzone)
        if (normalizedMag > 1.0)
            normalizedMag := 1.0

        ; Direction components
        outX := (rawX / magnitude) * normalizedMag
        outY := (rawY / magnitude) * normalizedMag
    }

    static IsPressed(buttonMask) {
        return (this.PressedButtons & buttonMask) != 0
    }

    static IsReleased(buttonMask) {
        return (this.ReleasedButtons & buttonMask) != 0
    }

    static IsHeld(buttonMask) {
        return (this.CurrentButtons & buttonMask) != 0
    }

    static Reset() {
        this.PacketNumber := 0
        this.LastPacketNumber := 0
        this.CurrentButtons := 0
        this.PreviousButtons := 0
        this.PressedButtons := 0
        this.ReleasedButtons := 0
        this.LeftTrigger := 0
        this.RightTrigger := 0
        this.LeftStickX := 0.0
        this.LeftStickY := 0.0
        this.RightStickX := 0.0
        this.RightStickY := 0.0
        this.HasActiveInput := false
    }
}
