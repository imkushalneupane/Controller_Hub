#Requires AutoHotkey v2.0

class TrayManager {
    static TrayMenu := A_TrayMenu

    static Init() {
        A_IconTip := "Controller Hub - Initializing..."
        this.TrayMenu.Delete() ; Clear default AHK menu items

        ; --- Polished Quick-Settings Tray Menu ---
        this.TrayMenu.Add("Controller Hub", ObjBindMethod(this, "OnSettingsClick"))
        this.TrayMenu.Default := "Controller Hub" ; Double-click opens Settings
        this.TrayMenu.Add() ; Separator

        ; Operating Modes
        this.TrayMenu.Add("Desktop Mode", ObjBindMethod(this, "OnDesktopModeClick"))
        this.TrayMenu.Add("Idle Mode (Pass-Through)", ObjBindMethod(this, "OnIdleModeClick"))
        this.TrayMenu.Add() ; Separator

        ; D-Pad Modes
        this.TrayMenu.Add("D-Pad: Media Mode (Arrows)", ObjBindMethod(this, "OnDpadMediaClick"))
        this.TrayMenu.Add("D-Pad: Navigation Mode (Clean)", ObjBindMethod(this, "OnDpadNavClick"))
        this.TrayMenu.Add() ; Separator

        ; Power Profiles
        this.TrayMenu.Add("Auto Power Detect", ObjBindMethod(this, "OnAutoPowerClick"))
        this.TrayMenu.Add("Force AC Power", ObjBindMethod(this, "OnForceACClick"))
        this.TrayMenu.Add("Force Battery Power", ObjBindMethod(this, "OnForceBatteryClick"))
        this.TrayMenu.Add() ; Separator

        ; Quick Actions
        this.TrayMenu.Add("Open Radial Menu", ObjBindMethod(this, "OnRadialClick"))
        this.TrayMenu.Add("Lock Workstation", ObjBindMethod(this, "OnLockClick"))
        this.TrayMenu.Add() ; Separator

        ; Configuration & Exit
        this.TrayMenu.Add("Settings & Diagnostics...", ObjBindMethod(this, "OnSettingsClick"))
        this.TrayMenu.Add("Exit Controller Hub", ObjBindMethod(this, "OnExitClick"))

        ; Subscribe to state changes
        StateManager.RegisterListener(ObjBindMethod(this, "OnStateChanged"))

        this.UpdateDisplay()
    }

    static UpdateDisplay() {
        isDesktop := (StateManager.CurrentMode == "Desktop")
        isIdle := (StateManager.CurrentMode == "Idle")
        isAuto := (!StateManager.IsManualPowerOverride)
        isAC := (StateManager.IsManualPowerOverride && StateManager.CurrentPowerProfile == "AC")
        isBat := (StateManager.IsManualPowerOverride && StateManager.CurrentPowerProfile == "Battery")

        try {
            if isDesktop
                this.TrayMenu.Check("Desktop Mode")
            else
                this.TrayMenu.Uncheck("Desktop Mode")

            if isIdle
                this.TrayMenu.Check("Idle Mode (Pass-Through)")
            else
                this.TrayMenu.Uncheck("Idle Mode (Pass-Through)")

            if isAuto
                this.TrayMenu.Check("Auto Power Detect")
            else
                this.TrayMenu.Uncheck("Auto Power Detect")

            if isAC
                this.TrayMenu.Check("Force AC Power")
            else
                this.TrayMenu.Uncheck("Force AC Power")

            if isBat
                this.TrayMenu.Check("Force Battery Power")
            else
                this.TrayMenu.Uncheck("Force Battery Power")

            isMedia := (StateManager.DpadMode == "Media")
            if isMedia {
                this.TrayMenu.Check("D-Pad: Media Mode (Arrows)")
                this.TrayMenu.Uncheck("D-Pad: Navigation Mode (Clean)")
            } else {
                this.TrayMenu.Uncheck("D-Pad: Media Mode (Arrows)")
                this.TrayMenu.Check("D-Pad: Navigation Mode (Clean)")
            }
        }

        modeLabel := StateManager.CurrentMode
        dpadLabel := StateManager.DpadMode
        powerLabel := StateManager.CurrentPowerProfile . (StateManager.IsManualPowerOverride ? " (Manual)" : " (Auto)")
        connLabel := StateManager.IsControllerConnected ? "Connected" : "Disconnected"

        A_IconTip := "Controller Hub`nMode: " . modeLabel . "`nD-Pad: " . dpadLabel . "`nPower: " . powerLabel . "`nHardware: " . connLabel
    }

    static OnStateChanged(eventType, arg1, arg2) {
        this.UpdateDisplay()
    }

    static OnDesktopModeClick(*) {
        ModeManager.SetMode("Desktop")
    }

    static OnIdleModeClick(*) {
        ModeManager.SetMode("Idle")
    }

    static OnDpadMediaClick(*) {
        StateManager.SetDpadMode("Media")
        HapticManager.PlayDpadModeFeedback("Media")
        Notifications.Show("D-Pad Mode: Media", 1800, "00B4D8", "ARROWS ACTIVE // YOUTUBE & MEDIA")
    }

    static OnDpadNavClick(*) {
        StateManager.SetDpadMode("Navigation")
        HapticManager.PlayDpadModeFeedback("Navigation")
        Notifications.Show("D-Pad Mode: Navigation", 1800, "00FFCC", "SYNTHETIC ARROWS OFF // EXPLORER")
    }

    static OnAutoPowerClick(*) {
        PowerManager.RestoreAuto()
    }

    static OnForceACClick(*) {
        StateManager.SetPowerProfile("AC", true)
    }

    static OnForceBatteryClick(*) {
        StateManager.SetPowerProfile("Battery", true)
    }

    static OnRadialClick(*) {
        StateManager.SetRadialMenuOpen(!StateManager.IsRadialMenuOpen)
    }

    static OnLockClick(*) {
        DllCall("user32\LockWorkStation")
    }

    static OnSettingsClick(*) {
        StateManager.SetSettingsOpen(!StateManager.IsSettingsOpen)
    }

    static OnExitClick(*) {
        ExitApp()
    }
}
