#Requires AutoHotkey v2.0

class ConfigManager {
    static ConfigDir := RegExReplace(A_LineFile, "\\[^\\]+$")
    static SettingsFile := ConfigManager.ConfigDir . "\Settings.ini"

    ; Controller Settings
    static Deadzone := 0.20
    static TriggerThreshold := 30
    static InvertVerticalMouse := 0
    static MultiPressWindowMs := 450
    static LBHoldThresholdMs := 350

    ; Mouse Settings
    static AC_Sensitivity := 14
    static Battery_Sensitivity := 10
    static ScrollSpeed := 1

    ; Polling Settings
    static AC_DesktopMs := 10
    static Battery_DesktopMs := 30
    static IdleMs := 100
    static InactivityDecayMs := 1000
    static RelaxedDesktopMs := 100

    ; Inactivity Settings
    static AC_TimeoutMinutes := 30
    static Battery_TimeoutMinutes := 5

    ; Radial Menu Items: Array of {Label, Path}
    static RadialItems := []

    static Init() {
        this.LoadSettings()
    }

    static LoadSettings() {
        if !FileExist(this.SettingsFile)
            return

        ; Controller
        this.Deadzone := Float(IniRead(this.SettingsFile, "Controller", "Deadzone", "0.20"))
        this.TriggerThreshold := Integer(IniRead(this.SettingsFile, "Controller", "TriggerThreshold", "30"))
        this.InvertVerticalMouse := Integer(IniRead(this.SettingsFile, "Controller", "InvertVerticalMouse", "0"))
        this.MultiPressWindowMs := Integer(IniRead(this.SettingsFile, "Controller", "MultiPressWindowMs", "350"))
        this.LBHoldThresholdMs := Integer(IniRead(this.SettingsFile, "Controller", "LBHoldThresholdMs", "350"))

        ; Mouse
        this.AC_Sensitivity := Integer(IniRead(this.SettingsFile, "Mouse", "AC_Sensitivity", "14"))
        this.Battery_Sensitivity := Integer(IniRead(this.SettingsFile, "Mouse", "Battery_Sensitivity", "10"))
        this.ScrollSpeed := Integer(IniRead(this.SettingsFile, "Mouse", "ScrollSpeed", "1"))

        ; Polling
        this.AC_DesktopMs := Integer(IniRead(this.SettingsFile, "Polling", "AC_DesktopMs", "10"))
        this.Battery_DesktopMs := Integer(IniRead(this.SettingsFile, "Polling", "Battery_DesktopMs", "30"))
        this.IdleMs := Integer(IniRead(this.SettingsFile, "Polling", "IdleMs", "100"))
        this.InactivityDecayMs := Integer(IniRead(this.SettingsFile, "Polling", "InactivityDecayMs", "1000"))
        this.RelaxedDesktopMs := Integer(IniRead(this.SettingsFile, "Polling", "RelaxedDesktopMs", "100"))

        ; Inactivity
        this.AC_TimeoutMinutes := Integer(IniRead(this.SettingsFile, "Inactivity", "AC_TimeoutMinutes", "30"))
        this.Battery_TimeoutMinutes := Integer(IniRead(this.SettingsFile, "Inactivity", "Battery_TimeoutMinutes", "5"))

        ; Radial Menu Items
        this.RadialItems := []
        Loop 8 {
            lbl := IniRead(this.SettingsFile, "RadialMenu", "Item" . A_Index . "_Label", "")
            pth := IniRead(this.SettingsFile, "RadialMenu", "Item" . A_Index . "_Path", "")
            if (lbl != "" && pth != "")
                this.RadialItems.Push({Label: lbl, Path: pth})
        }
    }

    static SaveSetting(section, key, value) {
        try {
            IniWrite(String(value), this.SettingsFile, section, key)
            return true
        } catch {
            return false
        }
    }
}
