#Requires AutoHotkey v2.0

class XInput {
    static hModule := 0
    static pGetStateEx := 0
    static pGetState := 0
    static pSetState := 0

    ; Button Constants
    static DPAD_UP        := 0x0001
    static DPAD_DOWN      := 0x0002
    static DPAD_LEFT      := 0x0004
    static DPAD_RIGHT     := 0x0008
    static START          := 0x0010
    static BACK           := 0x0020
    static LEFT_THUMB     := 0x0040
    static RIGHT_THUMB    := 0x0080
    static LEFT_SHOULDER  := 0x0100 ; LB
    static RIGHT_SHOULDER := 0x0200 ; RB
    static GUIDE          := 0x0400 ; Xbox Guide Button (Ordinal 100)
    static A              := 0x1000
    static B              := 0x2000
    static X              := 0x4000
    static Y              := 0x8000

    ; Return Codes
    static SUCCESS := 0
    static DEVICE_NOT_CONNECTED := 1167 ; 0x48F

    static Init() {
        if (this.hModule != 0)
            return true

        ; Try loading modern XInput 1.4 (Win 8/10/11), fallback to 1.3
        this.hModule := DllCall("kernel32\LoadLibrary", "Str", "xinput1_4.dll", "Ptr")
        if !this.hModule
            this.hModule := DllCall("kernel32\LoadLibrary", "Str", "xinput1_3.dll", "Ptr")

        if !this.hModule
            return false

        ; Ordinal 100 exposes XInputGetStateEx with Guide button support (bit 0x0400)
        this.pGetStateEx := DllCall("kernel32\GetProcAddress", "Ptr", this.hModule, "Ptr", 100, "Ptr")
        this.pGetState := DllCall("kernel32\GetProcAddress", "Ptr", this.hModule, "AStr", "XInputGetState", "Ptr")
        this.pSetState := DllCall("kernel32\GetProcAddress", "Ptr", this.hModule, "AStr", "XInputSetState", "Ptr")

        return (this.pGetStateEx != 0 || this.pGetState != 0)
    }

    ; Queries controller state using Ordinal 100 if available, standard API otherwise.
    ; pStateBuffer: Buffer(16, 0)
    static GetState(userIndex, pStateBuffer) {
        if (this.pGetStateEx != 0)
            return DllCall(this.pGetStateEx, "UInt", userIndex, "Ptr", pStateBuffer.Ptr, "UInt")
        else if (this.pGetState != 0)
            return DllCall(this.pGetState, "UInt", userIndex, "Ptr", pStateBuffer.Ptr, "UInt")
        return this.DEVICE_NOT_CONNECTED
    }

    ; Sends vibration speeds to the controller motors (0 - 65535)
    static SetState(userIndex, leftMotor := 0, rightMotor := 0) {
        if (this.pSetState == 0)
            return this.DEVICE_NOT_CONNECTED

        buf := Buffer(4, 0)
        NumPut("UShort", leftMotor, buf, 0)   ; wLeftMotorSpeed (low-frequency / heavy rumble)
        NumPut("UShort", rightMotor, buf, 2)  ; wRightMotorSpeed (high-frequency / sharp buzz)
        return DllCall(this.pSetState, "UInt", userIndex, "Ptr", buf.Ptr, "UInt")
    }

    static Free() {
        if (this.hModule != 0) {
            DllCall("kernel32\FreeLibrary", "Ptr", this.hModule)
            this.hModule := 0
            this.pGetStateEx := 0
            this.pGetState := 0
            this.pSetState := 0
        }
    }
}
