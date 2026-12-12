#Requires AutoHotkey v2.0

class ModeManager {
    static Init() {
        ; Listen for state changes if needed
    }

    static SetMode(newMode) {
        if (newMode == StateManager.CurrentMode)
            return false

        oldMode := StateManager.CurrentMode

        ; Leaving Desktop Mode -> release all synthetic mouse and keyboard presses
        if (oldMode == "Desktop") {
            this.ReleaseSyntheticInputs()
        }

        ; Commit mode change
        success := StateManager.SetMode(newMode)
        if (success) {
            ; Play tactile haptic pulse on controller
            HapticManager.PlayModeFeedback(newMode)
            ; Reconfigure polling timer for the new mode
            PollingManager.UpdateSchedule()
        }

        return success
    }

    static ToggleIdleDesktop() {
        if (StateManager.CurrentMode == "Idle")
            return this.SetMode("Desktop")
        else if (StateManager.CurrentMode == "Desktop")
            return this.SetMode("Idle")

        return false
    }

    static ReleaseSyntheticInputs() {
        ; Fail-safe release: unconditionally release common mouse and modifier keys
        try {
            InputMapper.EmergencyReleaseAll()
            if GetKeyState("LButton")
                SendInput("{LButton up}")
            if GetKeyState("RButton")
                SendInput("{RButton up}")
            if GetKeyState("MButton")
                SendInput("{MButton up}")
            if GetKeyState("Shift")
                SendInput("{Shift up}")
            if GetKeyState("Ctrl")
                SendInput("{Ctrl up}")
            if GetKeyState("Alt")
                SendInput("{Alt up}")
            if GetKeyState("LWin")
                SendInput("{LWin up}")
        }
    }
}
