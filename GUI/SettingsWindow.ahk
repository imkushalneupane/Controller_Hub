#Requires AutoHotkey v2.0
#Include "GdipHelper.ahk"

class SettingsWindow {
    static MainGui := 0
    static StatusTimer := 0
    static Tabs := 0

    ; 2D Stick Radar Visualizer Handles
    static PicRadar := 0
    static RadarHBitmap := 0
    static RadarHdcMem := 0
    static RadarObm := 0
    static RadarGraphics := 0

    ; Top Header Quick Status
    static TxtHeaderStatus := 0

    ; Diagnostic Labels (Tab 4)
    static TxtDiagController := 0
    static TxtDiagMode := 0
    static TxtDiagPower := 0
    static TxtDiagEcoQoS := 0
    static TxtDiagPolling := 0
    static TxtDiagTimerRes := 0
    static TxtDiagPriority := 0
    static TxtDiagButtons := 0
    static TxtDiagLeftStick := 0
    static TxtDiagRightStick := 0
    static TxtDiagTriggers := 0

    ; Mode & Power Radio Controls
    static RadModeIdle := 0
    static RadModeDesktop := 0
    static RadPowerAuto := 0
    static RadPowerAC := 0
    static RadPowerBattery := 0

    ; Feature Checkboxes
    static ChkInvertMouse := 0

    ; Sliders & Value Display Labels
    static SldDeadzone := 0, LblDeadzoneVal := 0
    static SldACSens := 0, LblACSensVal := 0
    static SldBatSens := 0, LblBatSensVal := 0
    static SldScrollSpeed := 0, LblScrollSpeedVal := 0
    static SldTriggerThresh := 0, LblTriggerThreshVal := 0
    static SldACPolling := 0, LblACPollingVal := 0
    static SldBatPolling := 0, LblBatPollingVal := 0
    static SldIdlePolling := 0, LblIdlePollingVal := 0
    static SldACTimeout := 0, LblACTimeoutVal := 0
    static SldBatTimeout := 0, LblBatTimeoutVal := 0
    static SldHoldThresh := 0, LblHoldThreshVal := 0
    static SldMultiPress := 0, LblMultiPressVal := 0

    ; Radial Menu Slot Edit Controls
    static EditRadialLabels := []
    static EditRadialPaths := []

    ; Hardcoded Factory Defaults
    static DefDeadzone := 0.20
    static DefInvertVerticalMouse := 0
    static DefAC_Sensitivity := 14
    static DefBattery_Sensitivity := 10
    static DefScrollSpeed := 1
    static DefTriggerThreshold := 30
    static DefAC_DesktopMs := 10
    static DefBattery_DesktopMs := 30
    static DefIdleMs := 100
    static DefAC_TimeoutMinutes := 30
    static DefBattery_TimeoutMinutes := 5
    static DefLBHoldThresholdMs := 350
    static DefMultiPressWindowMs := 450

    static Init() {
        this.StatusTimer := ObjBindMethod(this, "UpdateLiveStatus")
        StateManager.RegisterListener(ObjBindMethod(this, "OnStateChanged"))
    }

    static BuildGui() {
        if (this.MainGui != 0)
            return

        ; Cinematic dark palette inspired by TLOU2 UI
        this.MainGui := Gui("+Resize +MinSize680x560", "CONTROLLER HUB // SETTINGS & CONFIGURATION")
        this.MainGui.BackColor := "131515"
        this.MainGui.SetFont("s9 cE5E7EB", "Segoe UI")
        this.MainGui.OnEvent("Close", ObjBindMethod(this, "OnClose"))

        ; Enable Windows Dark Title Bar
        try {
            pref := Buffer(4, 0)
            NumPut("Int", 1, pref, 0)
            DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", this.MainGui.Hwnd, "UInt", 20, "Ptr", pref.Ptr, "UInt", 4)
        }

        ; Initialize GDI+ Surface for 2D Stick Radar Visualizer
        GdipHelper.Startup()
        GdipHelper.CreateDIBSection(300, 150, &hBmp, &hdc, &obm)
        this.RadarHBitmap := hBmp
        this.RadarHdcMem := hdc
        this.RadarObm := obm
        this.RadarGraphics := GdipHelper.GraphicsFromHDC(this.RadarHdcMem)

        ; Header Title Block
        this.MainGui.SetFont("s14 bold cE5E7EB", "Segoe UI Semibold")
        this.MainGui.AddText("x25 y14 w280 h24", "CONTROLLER HUB")
        this.MainGui.SetFont("s8 c588157", "Segoe UI")
        this.MainGui.AddText("x25 y38 w280 h16", "PRECISION INPUT & POWER AUTOMATION")

        ; Top Live Status Header Pill
        this.MainGui.SetFont("s9 cA3B18A", "Consolas")
        this.TxtHeaderStatus := this.MainGui.AddText("x310 y18 w345 h36 Right", "MODE: Idle | POWER: AC | POLLING: 100ms")

        ; Accent Line
        this.MainGui.AddProgress("x25 y58 w630 h2 Background283618 c588157", 100)

        ; --- TAB NAVIGATION CONTAINER ---
        this.MainGui.SetFont("s9 bold cA3B18A", "Segoe UI")
        this.Tabs := this.MainGui.AddTab3("x25 y68 w630 h430", [
            "  Mouse & Sticks  ",
            "  Power & Polling  ",
            "  Buttons & Modes  ",
            "  Radial Menu  ",
            "  Live Diagnostics  "
        ])
        this.MainGui.SetFont("s9 norm cE5E7EB", "Segoe UI")

        ; ======================================================================
        ; TAB 1: MOUSE & STICKS
        ; ======================================================================
        this.Tabs.UseTab(1)

        ; Group 1: Right Stick Cursor
        this.MainGui.SetFont("s9 bold cA3B18A", "Segoe UI")
        this.MainGui.AddGroupBox("x40 y100 w600 h245", "Right Stick — Cursor Speed & Dynamics")
        this.MainGui.SetFont("s9 norm cE5E7EB", "Segoe UI")

        ; AC Sensitivity
        this.MainGui.AddText("x55 y126 w220", "Cursor Speed (AC Power)")
        this.LblACSensVal := this.MainGui.AddText("x535 y126 w60 Right cA3B18A", String(ConfigManager.AC_Sensitivity) . " px")
        btnResetACSens := this.MainGui.AddButton("x600 y123 w25 h20", "↺")
        btnResetACSens.ToolTip := "Reset AC Cursor Speed to default"
        btnResetACSens.OnEvent("Click", ObjBindMethod(this, "ResetSetting_ACSens"))
        this.SldACSens := this.MainGui.AddSlider("x55 y146 w570 Range4-40 TickInterval4 ToolTipTop", ConfigManager.AC_Sensitivity)
        this.SldACSens.OnEvent("Change", (ctrl, *) => this.LblACSensVal.Value := String(ctrl.Value) . " px")

        ; Battery Sensitivity
        this.MainGui.AddText("x55 y180 w220", "Cursor Speed (Battery Power)")
        this.LblBatSensVal := this.MainGui.AddText("x535 y180 w60 Right cA3B18A", String(ConfigManager.Battery_Sensitivity) . " px")
        btnResetBatSens := this.MainGui.AddButton("x600 y177 w25 h20", "↺")
        btnResetBatSens.ToolTip := "Reset Battery Cursor Speed to default"
        btnResetBatSens.OnEvent("Click", ObjBindMethod(this, "ResetSetting_BatSens"))
        this.SldBatSens := this.MainGui.AddSlider("x55 y200 w570 Range4-40 TickInterval4 ToolTipTop", ConfigManager.Battery_Sensitivity)
        this.SldBatSens.OnEvent("Change", (ctrl, *) => this.LblBatSensVal.Value := String(ctrl.Value) . " px")

        ; Stick Deadzone
        this.MainGui.AddText("x55 y234 w220", "Stick Radial Deadzone")
        this.LblDeadzoneVal := this.MainGui.AddText("x535 y234 w60 Right cA3B18A", Format("{:0.2f}", ConfigManager.Deadzone))
        btnResetDz := this.MainGui.AddButton("x600 y231 w25 h20", "↺")
        btnResetDz.ToolTip := "Reset Deadzone to default"
        btnResetDz.OnEvent("Click", ObjBindMethod(this, "ResetSetting_Deadzone"))
        currDzVal := Integer(ConfigManager.Deadzone * 100)
        this.SldDeadzone := this.MainGui.AddSlider("x55 y254 w570 Range5-40 TickInterval5 ToolTipTop", currDzVal)
        this.SldDeadzone.OnEvent("Change", ObjBindMethod(this, "OnDeadzoneChange"))

        ; Invert Y Checkbox
        this.ChkInvertMouse := this.MainGui.AddCheckbox("x55 y290 w400 h22", "Invert Vertical Mouse Y-Axis (Flight Inversion)")

        ; Group 2: Left Stick Scrolling & Turbo
        this.MainGui.SetFont("s9 bold cA3B18A", "Segoe UI")
        this.MainGui.AddGroupBox("x40 y352 w600 h135", "Left Stick — Scrolling & Turbo Speed")
        this.MainGui.SetFont("s9 norm cE5E7EB", "Segoe UI")

        this.MainGui.AddText("x55 y378 w180", "Scroll Speed Factor")
        this.LblScrollSpeedVal := this.MainGui.AddText("x240 y378 w45 Right cA3B18A", String(ConfigManager.ScrollSpeed) . "x")
        btnResetScroll := this.MainGui.AddButton("x290 y375 w25 h20", "↺")
        btnResetScroll.ToolTip := "Reset Scroll Speed to default"
        btnResetScroll.OnEvent("Click", ObjBindMethod(this, "ResetSetting_ScrollSpeed"))
        this.SldScrollSpeed := this.MainGui.AddSlider("x55 y398 w260 Range1-8 TickInterval1 ToolTipTop", ConfigManager.ScrollSpeed)
        this.SldScrollSpeed.OnEvent("Change", (ctrl, *) => this.LblScrollSpeedVal.Value := String(ctrl.Value) . "x")

        ; Turbo Info Note
        this.MainGui.SetFont("s8 c588157", "Segoe UI")
        this.MainGui.AddText("x335 y375 w290 h95", "TURBO ACCELERATION`n`n• Hold Right Trigger (RT) while moving mouse for up to 3.0x speed boost.`n• Hold Left Trigger (LT) while scrolling for 3.0x rapid wheel scroll.")
        this.MainGui.SetFont("s9 norm cE5E7EB", "Segoe UI")

        ; ======================================================================
        ; TAB 2: POWER & POLLING
        ; ======================================================================
        this.Tabs.UseTab(2)

        ; Group 1: Dynamic Polling Rates
        this.MainGui.SetFont("s9 bold cA3B18A", "Segoe UI")
        this.MainGui.AddGroupBox("x40 y100 w600 h190", "Hardware Polling Rates")
        this.MainGui.SetFont("s9 norm cE5E7EB", "Segoe UI")

        ; AC Polling
        this.MainGui.AddText("x55 y124 w240", "Desktop Active Polling (AC Power)")
        this.LblACPollingVal := this.MainGui.AddText("x535 y124 w60 Right cA3B18A", String(ConfigManager.AC_DesktopMs) . " ms")
        btnResetACPoll := this.MainGui.AddButton("x600 y121 w25 h20", "↺")
        btnResetACPoll.ToolTip := "Reset AC Polling to default"
        btnResetACPoll.OnEvent("Click", ObjBindMethod(this, "ResetSetting_ACPolling"))
        this.SldACPolling := this.MainGui.AddSlider("x55 y144 w570 Range4-30 TickInterval2 ToolTipTop", ConfigManager.AC_DesktopMs)
        this.SldACPolling.OnEvent("Change", (ctrl, *) => this.LblACPollingVal.Value := String(ctrl.Value) . " ms")

        ; Battery Polling
        this.MainGui.AddText("x55 y176 w240", "Desktop Active Polling (Battery Power)")
        this.LblBatPollingVal := this.MainGui.AddText("x535 y176 w60 Right cA3B18A", String(ConfigManager.Battery_DesktopMs) . " ms")
        btnResetBatPoll := this.MainGui.AddButton("x600 y173 w25 h20", "↺")
        btnResetBatPoll.ToolTip := "Reset Battery Polling to default"
        btnResetBatPoll.OnEvent("Click", ObjBindMethod(this, "ResetSetting_BatPolling"))
        this.SldBatPolling := this.MainGui.AddSlider("x55 y196 w570 Range10-60 TickInterval10 ToolTipTop", ConfigManager.Battery_DesktopMs)
        this.SldBatPolling.OnEvent("Change", (ctrl, *) => this.LblBatPollingVal.Value := String(ctrl.Value) . " ms")

        ; Idle Polling
        this.MainGui.AddText("x55 y228 w240", "Idle Mode Polling (Pass-Through / Standby)")
        this.LblIdlePollingVal := this.MainGui.AddText("x535 y228 w60 Right cA3B18A", String(ConfigManager.IdleMs) . " ms")
        btnResetIdlePoll := this.MainGui.AddButton("x600 y225 w25 h20", "↺")
        btnResetIdlePoll.ToolTip := "Reset Idle Polling to default"
        btnResetIdlePoll.OnEvent("Click", ObjBindMethod(this, "ResetSetting_IdlePolling"))
        this.SldIdlePolling := this.MainGui.AddSlider("x55 y248 w570 Range50-200 TickInterval25 ToolTipTop", ConfigManager.IdleMs)
        this.SldIdlePolling.OnEvent("Change", (ctrl, *) => this.LblIdlePollingVal.Value := String(ctrl.Value) . " ms")

        ; Group 2: Timeouts & Power Override
        this.MainGui.SetFont("s9 bold cA3B18A", "Segoe UI")
        this.MainGui.AddGroupBox("x40 y296 w600 h190", "Inactivity Auto-Sleep & Power Profile")
        this.MainGui.SetFont("s9 norm cE5E7EB", "Segoe UI")

        ; AC Inactivity
        this.MainGui.AddText("x55 y318 w180", "AC Inactivity Timeout")
        this.LblACTimeoutVal := this.MainGui.AddText("x240 y318 w45 Right cA3B18A", String(ConfigManager.AC_TimeoutMinutes) . " m")
        btnResetACTimeout := this.MainGui.AddButton("x290 y315 w25 h20", "↺")
        btnResetACTimeout.ToolTip := "Reset AC Timeout to default"
        btnResetACTimeout.OnEvent("Click", ObjBindMethod(this, "ResetSetting_ACTimeout"))
        this.SldACTimeout := this.MainGui.AddSlider("x55 y338 w260 Range5-60 TickInterval5 ToolTipTop", ConfigManager.AC_TimeoutMinutes)
        this.SldACTimeout.OnEvent("Change", (ctrl, *) => this.LblACTimeoutVal.Value := String(ctrl.Value) . " m")

        ; Battery Inactivity
        this.MainGui.AddText("x350 y318 w180", "Battery Inactivity Timeout")
        this.LblBatTimeoutVal := this.MainGui.AddText("x535 y318 w45 Right cA3B18A", String(ConfigManager.Battery_TimeoutMinutes) . " m")
        btnResetBatTimeout := this.MainGui.AddButton("x585 y315 w25 h20", "↺")
        btnResetBatTimeout.ToolTip := "Reset Battery Timeout to default"
        btnResetBatTimeout.OnEvent("Click", ObjBindMethod(this, "ResetSetting_BatTimeout"))
        this.SldBatTimeout := this.MainGui.AddSlider("x350 y338 w260 Range1-20 TickInterval2 ToolTipTop", ConfigManager.Battery_TimeoutMinutes)
        this.SldBatTimeout.OnEvent("Change", (ctrl, *) => this.LblBatTimeoutVal.Value := String(ctrl.Value) . " m")

        ; Power Override Radios
        this.MainGui.AddText("x55 y380 w300", "Power Profile Override:")
        this.RadPowerAuto := this.MainGui.AddRadio("x55 y402 w160 h22 Group", "Auto (Detect)")
        this.RadPowerAC := this.MainGui.AddRadio("x230 y402 w150 h22", "Force AC Power")
        this.RadPowerBattery := this.MainGui.AddRadio("x400 y402 w160 h22", "Force Battery Power")
        this.RadPowerAuto.OnEvent("Click", (ctrl, *) => this.OnPowerRadioSelected("Auto"))
        this.RadPowerAC.OnEvent("Click", (ctrl, *) => this.OnPowerRadioSelected("AC"))
        this.RadPowerBattery.OnEvent("Click", (ctrl, *) => this.OnPowerRadioSelected("Battery"))

        this.MainGui.SetFont("s8 c588157", "Segoe UI")
        this.MainGui.AddText("x55 y440 w570 h36", "🌿 Windows EcoQoS (Efficiency Mode / E-cores) is automatically engaged when on Battery or in Idle mode to minimize CPU power draw.")
        this.MainGui.SetFont("s9 norm cE5E7EB", "Segoe UI")

        ; ======================================================================
        ; TAB 3: BUTTONS & MODES
        ; ======================================================================
        this.Tabs.UseTab(3)

        ; Group 1: Operating Mode
        this.MainGui.SetFont("s9 bold cA3B18A", "Segoe UI")
        this.MainGui.AddGroupBox("x40 y100 w600 h80", "Active Operating Mode")
        this.MainGui.SetFont("s9 norm cE5E7EB", "Segoe UI")

        this.RadModeIdle := this.MainGui.AddRadio("x55 y124 w250 h22 Group", "Idle Mode (Games / Pass-Through)")
        this.RadModeDesktop := this.MainGui.AddRadio("x325 y124 w260 h22", "Desktop Mode (Mouse Emulation)")
        this.RadModeIdle.OnEvent("Click", (ctrl, *) => this.OnModeRadioSelected("Idle"))
        this.RadModeDesktop.OnEvent("Click", (ctrl, *) => this.OnModeRadioSelected("Desktop"))
        this.MainGui.SetFont("s8 c9CA3AF", "Segoe UI")
        this.MainGui.AddText("x55 y150 w570", "Desktop Mode controls mouse & shortcuts. Idle Mode disables emulation for clean raw game input.")
        this.MainGui.SetFont("s9 norm cE5E7EB", "Segoe UI")

        ; Group 2: Actuation Delays & Thresholds
        this.MainGui.SetFont("s9 bold cA3B18A", "Segoe UI")
        this.MainGui.AddGroupBox("x40 y186 w600 h195", "Actuation Delays & Thresholds")
        this.MainGui.SetFont("s9 norm cE5E7EB", "Segoe UI")

        ; Trigger Threshold
        this.MainGui.AddText("x55 y210 w250", "Trigger Actuation Threshold (LT / RT)")
        this.LblTriggerThreshVal := this.MainGui.AddText("x535 y210 w60 Right cA3B18A", String(ConfigManager.TriggerThreshold))
        btnResetTrig := this.MainGui.AddButton("x600 y207 w25 h20", "↺")
        btnResetTrig.ToolTip := "Reset Trigger Threshold to default"
        btnResetTrig.OnEvent("Click", ObjBindMethod(this, "ResetSetting_TriggerThresh"))
        this.SldTriggerThresh := this.MainGui.AddSlider("x55 y230 w570 Range10-100 TickInterval10 ToolTipTop", ConfigManager.TriggerThreshold)
        this.SldTriggerThresh.OnEvent("Change", (ctrl, *) => this.LblTriggerThreshVal.Value := String(ctrl.Value))

        ; LB Hold Delay
        this.MainGui.AddText("x55 y262 w320", "LB Hold Delay (Tap = Right Click, Hold = Radial)")
        this.LblHoldThreshVal := this.MainGui.AddText("x535 y262 w60 Right cA3B18A", String(ConfigManager.LBHoldThresholdMs) . " ms")
        btnResetHoldThresh := this.MainGui.AddButton("x600 y259 w25 h20", "↺")
        btnResetHoldThresh.ToolTip := "Reset LB Hold Delay to default"
        btnResetHoldThresh.OnEvent("Click", ObjBindMethod(this, "ResetSetting_HoldThresh"))
        this.SldHoldThresh := this.MainGui.AddSlider("x55 y282 w570 Range200-600 TickInterval50 ToolTipTop", ConfigManager.LBHoldThresholdMs)
        this.SldHoldThresh.OnEvent("Change", (ctrl, *) => this.LblHoldThreshVal.Value := String(ctrl.Value) . " ms")

        ; Guide Multi-Press Window
        this.MainGui.AddText("x55 y314 w320", "Guide Multi-Tap Recognition Window")
        this.LblMultiPressVal := this.MainGui.AddText("x535 y314 w60 Right cA3B18A", String(ConfigManager.MultiPressWindowMs) . " ms")
        btnResetMultiPress := this.MainGui.AddButton("x600 y311 w25 h20", "↺")
        btnResetMultiPress.ToolTip := "Reset Guide Multi-Tap Window to default"
        btnResetMultiPress.OnEvent("Click", ObjBindMethod(this, "ResetSetting_MultiPress"))
        this.SldMultiPress := this.MainGui.AddSlider("x55 y334 w570 Range250-600 TickInterval50 ToolTipTop", ConfigManager.MultiPressWindowMs)
        this.SldMultiPress.OnEvent("Change", (ctrl, *) => this.LblMultiPressVal.Value := String(ctrl.Value) . " ms")

        ; Group 3: Input Reference Card
        this.MainGui.SetFont("s9 bold cA3B18A", "Segoe UI")
        this.MainGui.AddGroupBox("x40 y386 w600 h100", "Quick Reference Shortcuts")
        this.MainGui.SetFont("s8 cD1D5DB", "Consolas")
        this.MainGui.AddText("x55 y402 w570", "GUIDE : Tap -> Toggle Mode | Double -> Lock PC | Hold 0.75s -> Settings Menu`nSTART : Tap -> Mouse XButton2 (Fwd) | Hold + Triggers -> Zoom (+/-) | Hold + LB -> Close Zoom | Hold + D-Pad -> Snap`nBACK  : Tap -> Mouse XButton1 (Back) | Hold + [A=Copy | X=Cut | Y=Paste | B=Del] | Hold + RS -> System`nFACE  : Y: Tap=f (Double=Toggle D-Pad, Hold=F11) | B: Alt-Tab (Hold=Win+D) | X: Mute/Close | A: Play/Pause")
        this.MainGui.SetFont("s9 norm cE5E7EB", "Segoe UI")

        ; ======================================================================
        ; TAB 4: RADIAL MENU
        ; ======================================================================
        this.Tabs.UseTab(4)

        slotTitles := [
            "Slot 1 — Top (D-Pad Up / North)",
            "Slot 2 — Right (D-Pad Right / East)",
            "Slot 3 — Bottom (D-Pad Down / South)",
            "Slot 4 — Left (D-Pad Left / West)"
        ]

        this.EditRadialLabels := []
        this.EditRadialPaths := []

        yPos := 102
        Loop 4 {
            slotIdx := A_Index
            this.MainGui.SetFont("s9 bold cA3B18A", "Segoe UI")
            this.MainGui.AddGroupBox("x40 y" . yPos . " w600 h80", slotTitles[slotIdx])
            this.MainGui.SetFont("s9 norm cE5E7EB", "Segoe UI")

            ; Label
            this.MainGui.AddText("x55 y" . (yPos + 24) . " w45", "Label:")
            edtLbl := this.MainGui.AddEdit("x102 y" . (yPos + 22) . " w120 h22", "")
            this.EditRadialLabels.Push(edtLbl)

            ; Target Path
            this.MainGui.AddText("x235 y" . (yPos + 24) . " w75", "Target Path:")
            edtPth := this.MainGui.AddEdit("x312 y" . (yPos + 22) . " w230 h22", "")
            this.EditRadialPaths.Push(edtPth)

            ; Browse Button
            btnBrowse := this.MainGui.AddButton("x550 y" . (yPos + 21) . " w75 h24", "Browse...")
            btnBrowse.OnEvent("Click", this.CreateBrowseHandler(slotIdx))

            yPos += 86
        }

        this.MainGui.SetFont("s8 c588157", "Segoe UI")
        this.MainGui.AddText("x40 y450 w600 h24", "💡 Hold Left Bumper (LB) to summon the Radial HUD. Flick stick or D-Pad to select, press A to launch.")
        this.MainGui.SetFont("s9 norm cE5E7EB", "Segoe UI")

        ; ======================================================================
        ; TAB 5: LIVE DIAGNOSTICS
        ; ======================================================================
        this.Tabs.UseTab(5)

        this.MainGui.SetFont("s9 bold cA3B18A", "Segoe UI")
        this.MainGui.AddGroupBox("x40 y100 w600 h165", "Hardware & Power Status")
        this.MainGui.SetFont("s9 cD1D5DB", "Consolas")

        this.TxtDiagController := this.MainGui.AddText("x55 y124 w280", "CONTROLLER : Disconnected")
        this.TxtDiagMode       := this.MainGui.AddText("x350 y124 w280", "MODE       : Idle")
        this.TxtDiagPower      := this.MainGui.AddText("x55 y150 w280", "POWER      : AC (Auto)")
        this.TxtDiagEcoQoS     := this.MainGui.AddText("x350 y150 w280", "ECO-QOS    : Enabled (E-Cores)")
        this.TxtDiagPolling    := this.MainGui.AddText("x55 y176 w280", "POLLING    : -- ms")
        this.TxtDiagTimerRes   := this.MainGui.AddText("x350 y176 w280", "TIMER RES  : Standard (15.6ms)")
        this.TxtDiagPriority   := this.MainGui.AddText("x55 y202 w570", "SCHEDULING : Normal (0x20)")

        this.MainGui.SetFont("s9 bold cA3B18A", "Segoe UI")
        this.MainGui.AddGroupBox("x40 y272 w600 h215", "Live Controller Inputs & 2D Stick Radar")
        this.MainGui.SetFont("s8 cD1D5DB", "Consolas")

        ; Left Side: Real-Time Hardware Readouts
        this.TxtDiagButtons    := this.MainGui.AddText("x55 y296 w250", "BUTTON BITMASK : 0x0000")
        this.TxtDiagLeftStick  := this.MainGui.AddText("x55 y326 w250", "LEFT STICK (X, Y) : (0.00, 0.00)")
        this.TxtDiagRightStick := this.MainGui.AddText("x55 y356 w250", "RIGHT STICK(X, Y) : (0.00, 0.00)")
        this.TxtDiagTriggers   := this.MainGui.AddText("x55 y386 w250", "TRIGGERS (LT, RT) : LT 0 | RT 0")

        this.MainGui.SetFont("s8 c588157", "Segoe UI")
        this.MainGui.AddText("x55 y426 w250 h40", "Live 10 Hz refresh rate.`nRuns strictly while window is open.")

        ; Right Side: 2D Analog Stick Radar Surface
        this.PicRadar := this.MainGui.AddPicture("x325 y295 w300 h150 +0xE", "")
        this.MainGui.SetFont("s8 c9CA3AF", "Segoe UI")
        this.MainGui.AddText("x325 y452 w300 h20 Center", "Amber Ring = Deadzone | Neon Dot = Stick Vector")
        this.MainGui.SetFont("s9 norm cE5E7EB", "Segoe UI")

        ; ======================================================================
        ; BOTTOM ACTION BAR (Outside Tabs)
        ; ======================================================================
        this.Tabs.UseTab()

        btnResetAll := this.MainGui.AddButton("x25 y510 w150 h34", "Reset All to Default")
        btnResetAll.OnEvent("Click", ObjBindMethod(this, "OnResetAllDefaults"))

        btnSave := this.MainGui.AddButton("x395 y510 w130 h34 Default", "Apply & Save")
        btnSave.OnEvent("Click", ObjBindMethod(this, "OnSaveClick"))

        btnClose := this.MainGui.AddButton("x535 y510 w120 h34", "Close")
        btnClose.OnEvent("Click", ObjBindMethod(this, "OnClose"))
    }

    ; --- PER-SETTING RESET HANDLERS ---
    static ResetSetting_Deadzone(*) {
        this.SldDeadzone.Value := Integer(this.DefDeadzone * 100)
        this.LblDeadzoneVal.Value := Format("{:0.2f}", this.DefDeadzone)
    }

    static ResetSetting_ACSens(*) {
        this.SldACSens.Value := this.DefAC_Sensitivity
        this.LblACSensVal.Value := String(this.DefAC_Sensitivity) . " px"
    }

    static ResetSetting_BatSens(*) {
        this.SldBatSens.Value := this.DefBattery_Sensitivity
        this.LblBatSensVal.Value := String(this.DefBattery_Sensitivity) . " px"
    }

    static ResetSetting_ScrollSpeed(*) {
        this.SldScrollSpeed.Value := this.DefScrollSpeed
        this.LblScrollSpeedVal.Value := String(this.DefScrollSpeed) . "x"
    }

    static ResetSetting_TriggerThresh(*) {
        this.SldTriggerThresh.Value := this.DefTriggerThreshold
        this.LblTriggerThreshVal.Value := String(this.DefTriggerThreshold)
    }

    static ResetSetting_ACPolling(*) {
        this.SldACPolling.Value := this.DefAC_DesktopMs
        this.LblACPollingVal.Value := String(this.DefAC_DesktopMs) . " ms"
    }

    static ResetSetting_BatPolling(*) {
        this.SldBatPolling.Value := this.DefBattery_DesktopMs
        this.LblBatPollingVal.Value := String(this.DefBattery_DesktopMs) . " ms"
    }

    static ResetSetting_IdlePolling(*) {
        this.SldIdlePolling.Value := this.DefIdleMs
        this.LblIdlePollingVal.Value := String(this.DefIdleMs) . " ms"
    }

    static ResetSetting_ACTimeout(*) {
        this.SldACTimeout.Value := this.DefAC_TimeoutMinutes
        this.LblACTimeoutVal.Value := String(this.DefAC_TimeoutMinutes) . " m"
    }

    static ResetSetting_BatTimeout(*) {
        this.SldBatTimeout.Value := this.DefBattery_TimeoutMinutes
        this.LblBatTimeoutVal.Value := String(this.DefBattery_TimeoutMinutes) . " m"
    }

    static ResetSetting_HoldThresh(*) {
        this.SldHoldThresh.Value := this.DefLBHoldThresholdMs
        this.LblHoldThreshVal.Value := String(this.DefLBHoldThresholdMs) . " ms"
    }

    static ResetSetting_MultiPress(*) {
        this.SldMultiPress.Value := this.DefMultiPressWindowMs
        this.LblMultiPressVal.Value := String(this.DefMultiPressWindowMs) . " ms"
    }

    ; --- LIVE SYSTEM MODE & POWER TOGGLE HANDLERS ---
    static OnModeRadioSelected(mode) {
        ModeManager.SetMode(mode)
    }

    static OnPowerRadioSelected(profile) {
        if (profile == "Auto") {
            StateManager.ClearManualPowerOverride()
        } else {
            StateManager.SetPowerProfile(profile, true)
        }
        PollingManager.UpdateSchedule()
    }

    static OnDeadzoneChange(ctrl, *) {
        val := ctrl.Value / 100.0
        this.LblDeadzoneVal.Value := Format("{:0.2f}", val)
    }

    static Show() {
        if (this.MainGui == 0)
            this.BuildGui()

        this.SyncValuesFromConfig()
        this.MainGui.Show("w680 h560 Center")
        SetTimer(this.StatusTimer, 100)
    }

    static Hide() {
        if (this.MainGui != 0) {
            this.MainGui.Hide()
            SetTimer(this.StatusTimer, 0)
        }
    }

    static SyncValuesFromConfig() {
        if (this.MainGui == 0)
            return

        ; Mode Radios
        currMode := StateManager.CurrentMode
        this.RadModeIdle.Value := (currMode == "Idle") ? 1 : 0
        this.RadModeDesktop.Value := (currMode == "Desktop") ? 1 : 0

        ; Power Radios
        if (!StateManager.IsManualPowerOverride) {
            this.RadPowerAuto.Value := 1
            this.RadPowerAC.Value := 0
            this.RadPowerBattery.Value := 0
        } else if (StateManager.CurrentPowerProfile == "AC") {
            this.RadPowerAuto.Value := 0
            this.RadPowerAC.Value := 1
            this.RadPowerBattery.Value := 0
        } else {
            this.RadPowerAuto.Value := 0
            this.RadPowerAC.Value := 0
            this.RadPowerBattery.Value := 1
        }

        ; Invert Y Checkbox
        this.ChkInvertMouse.Value := ConfigManager.InvertVerticalMouse ? 1 : 0

        ; Sliders
        dzInt := Integer(ConfigManager.Deadzone * 100)
        this.SldDeadzone.Value := dzInt
        this.LblDeadzoneVal.Value := Format("{:0.2f}", ConfigManager.Deadzone)

        this.SldACSens.Value := ConfigManager.AC_Sensitivity
        this.LblACSensVal.Value := String(ConfigManager.AC_Sensitivity) . " px"

        this.SldBatSens.Value := ConfigManager.Battery_Sensitivity
        this.LblBatSensVal.Value := String(ConfigManager.Battery_Sensitivity) . " px"

        this.SldScrollSpeed.Value := ConfigManager.ScrollSpeed
        this.LblScrollSpeedVal.Value := String(ConfigManager.ScrollSpeed) . "x"

        this.SldTriggerThresh.Value := ConfigManager.TriggerThreshold
        this.LblTriggerThreshVal.Value := String(ConfigManager.TriggerThreshold)

        this.SldACPolling.Value := ConfigManager.AC_DesktopMs
        this.LblACPollingVal.Value := String(ConfigManager.AC_DesktopMs) . " ms"

        this.SldBatPolling.Value := ConfigManager.Battery_DesktopMs
        this.LblBatPollingVal.Value := String(ConfigManager.Battery_DesktopMs) . " ms"

        this.SldIdlePolling.Value := ConfigManager.IdleMs
        this.LblIdlePollingVal.Value := String(ConfigManager.IdleMs) . " ms"

        this.SldACTimeout.Value := ConfigManager.AC_TimeoutMinutes
        this.LblACTimeoutVal.Value := String(ConfigManager.AC_TimeoutMinutes) . " m"

        this.SldBatTimeout.Value := ConfigManager.Battery_TimeoutMinutes
        this.LblBatTimeoutVal.Value := String(ConfigManager.Battery_TimeoutMinutes) . " m"

        this.SldHoldThresh.Value := ConfigManager.LBHoldThresholdMs
        this.LblHoldThreshVal.Value := String(ConfigManager.LBHoldThresholdMs) . " ms"

        this.SldMultiPress.Value := ConfigManager.MultiPressWindowMs
        this.LblMultiPressVal.Value := String(ConfigManager.MultiPressWindowMs) . " ms"

        ; Radial Menu Slot Inputs
        Loop 4 {
            slotIdx := A_Index
            lbl := ""
            pth := ""
            if (slotIdx <= ConfigManager.RadialItems.Length) {
                lbl := ConfigManager.RadialItems[slotIdx].Label
                pth := ConfigManager.RadialItems[slotIdx].Path
            }
            if (slotIdx <= this.EditRadialLabels.Length) {
                this.EditRadialLabels[slotIdx].Value := lbl
            }
            if (slotIdx <= this.EditRadialPaths.Length) {
                this.EditRadialPaths[slotIdx].Value := pth
            }
        }
    }

    static OnResetAllDefaults(*) {
        this.ChkInvertMouse.Value := this.DefInvertVerticalMouse
        this.ResetSetting_Deadzone()
        this.ResetSetting_ACSens()
        this.ResetSetting_BatSens()
        this.ResetSetting_ScrollSpeed()
        this.ResetSetting_TriggerThresh()
        this.ResetSetting_ACPolling()
        this.ResetSetting_BatPolling()
        this.ResetSetting_IdlePolling()
        this.ResetSetting_ACTimeout()
        this.ResetSetting_BatTimeout()
        this.ResetSetting_HoldThresh()
        this.ResetSetting_MultiPress()

        Notifications.Show("All settings reset to defaults. Click Apply to save.")
    }

    static UpdateLiveStatus() {
        if (this.MainGui == 0 || !WinExist("ahk_id " . this.MainGui.Hwnd))
            return

        modeStr := StateManager.CurrentMode
        powerStr := StateManager.CurrentPowerProfile . (StateManager.IsManualPowerOverride ? " (Manual)" : " (Auto)")
        pollStr := PollingManager.CurrentInterval . " ms" . (PollingManager.IsRelaxed ? " (Relaxed)" : "")
        connStr := StateManager.IsControllerConnected ? "Connected (Slot " . ControllerManager.ActiveSlot . ")" : "Disconnected"

        ; Header Strip
        this.TxtHeaderStatus.Value := "MODE: " . modeStr . " | POWER: " . powerStr . "`nPOLLING: " . pollStr

        ; Tab 4 Diagnostics
        this.TxtDiagController.Value := "CONTROLLER : " . connStr
        this.TxtDiagMode.Value       := "MODE       : " . modeStr
        this.TxtDiagPower.Value      := "POWER      : " . powerStr
        this.TxtDiagEcoQoS.Value     := "ECO-QOS    : " . (PowerManager.IsEcoQoSActive ? "Active (E-Cores)" : "Disabled (P-Cores)")
        this.TxtDiagPolling.Value    := "POLLING    : " . pollStr
        this.TxtDiagTimerRes.Value   := "TIMER RES  : " . (PollingManager.HasHighResTimer ? "1 ms (High Precision)" : "Standard (15.6 ms)")
        this.TxtDiagPriority.Value   := "SCHEDULING : " . (StateManager.CurrentMode == "Desktop" ? "Normal (0x20)" : "Below Normal / Eco (0x4000)")

        if (StateManager.IsControllerConnected) {
            btnHex := Format("0x{:04X}", InputProcessor.CurrentButtons)
            lx := Round(InputProcessor.LeftStickX, 2)
            ly := Round(InputProcessor.LeftStickY, 2)
            rx := Round(InputProcessor.RightStickX, 2)
            ry := Round(InputProcessor.RightStickY, 2)
            this.TxtDiagButtons.Value    := "BUTTON BITMASK : " . btnHex
            this.TxtDiagLeftStick.Value  := "LEFT STICK (X, Y) : (" . lx . ", " . ly . ")"
            this.TxtDiagRightStick.Value := "RIGHT STICK(X, Y) : (" . rx . ", " . ry . ")"
            this.TxtDiagTriggers.Value   := "TRIGGERS (LT, RT) : LT " . InputProcessor.LeftTrigger . " | RT " . InputProcessor.RightTrigger
        } else {
            this.TxtDiagButtons.Value    := "BUTTON BITMASK : (No Device)"
            this.TxtDiagLeftStick.Value  := "LEFT STICK (X, Y) : --"
            this.TxtDiagRightStick.Value := "RIGHT STICK(X, Y) : --"
            this.TxtDiagTriggers.Value   := "TRIGGERS (LT, RT) : --"
        }

        ; Render 2D Analog Stick Radar Surface
        this.RenderStickRadar()
    }

    static RenderStickRadar() {
        if (this.RadarGraphics == 0 || this.PicRadar == 0)
            return

        G := this.RadarGraphics
        r := 44.0
        cx1 := 75.0, cy1 := 70.0
        cx2 := 225.0, cy2 := 70.0

        ; Clear deep dark slate surface (#171B21)
        GdipHelper.GraphicsClear(G, 0xFF171B21)

        ; Current deadzone
        dzFrac := ConfigManager.Deadzone
        dzR := r * dzFrac

        ; Draw Scopes (1 = Left Stick, 2 = Right Stick)
        Loop 2 {
            isLeft := (A_Index == 1)
            cx := isLeft ? cx1 : cx2
            cy := isLeft ? cy1 : cy2
            title := isLeft ? "LEFT STICK (LS)" : "RIGHT STICK (RS)"

            stickX := isLeft ? InputProcessor.LeftStickX : InputProcessor.RightStickX
            stickY := isLeft ? InputProcessor.LeftStickY : InputProcessor.RightStickY
            mag := Sqrt((stickX * stickX) + (stickY * stickY))
            isOutside := (mag >= dzFrac)

            ; 1. Title Label
            GdipHelper.DrawString(G, title, "Segoe UI", 7.5, true, 0xFFA3B18A, cx - 60, 4, 120, 14, 1)

            ; 2. Outer Max Throw Boundary Circle
            pPenOuter := GdipHelper.CreatePen(0x44FFFFFF, 1.2)
            GdipHelper.DrawEllipse(G, pPenOuter, cx - r, cy - r, r * 2.0, r * 2.0)
            GdipHelper.DeletePen(pPenOuter)

            ; 3. Center Crosshairs (Subtle axes)
            pPenCross := GdipHelper.CreatePen(0x22FFFFFF, 1.0)
            GdipHelper.DrawLine(G, pPenCross, cx - r, cy, cx + r, cy)
            GdipHelper.DrawLine(G, pPenCross, cx, cy - r, cx, cy + r)
            GdipHelper.DeletePen(pPenCross)

            ; 4. Deadzone Threshold Region (Amber circle)
            pBrushDz := GdipHelper.CreateSolidBrush(0x18FFAA00)
            GdipHelper.FillEllipse(G, pBrushDz, cx - dzR, cy - dzR, dzR * 2.0, dzR * 2.0)
            GdipHelper.DeleteBrush(pBrushDz)

            pPenDz := GdipHelper.CreatePen(0x77FFAA00, 1.0)
            GdipHelper.DrawEllipse(G, pPenDz, cx - dzR, cy - dzR, dzR * 2.0, dzR * 2.0)
            GdipHelper.DeletePen(pPenDz)

            ; 5. Physical Stick Position Dot & Vector Line
            px := cx + (stickX * r)
            py := cy - (stickY * r) ; Invert Y for screen

            ; Vector line from center
            lineColor := isOutside ? 0xCC00FFCC : 0x338E9AA8
            pPenLine := GdipHelper.CreatePen(lineColor, isOutside ? 1.8 : 1.0)
            GdipHelper.DrawLine(G, pPenLine, cx, cy, px, py)
            GdipHelper.DeletePen(pPenLine)

            ; Live Position Dot
            dotColor := isOutside ? 0xFF00FFCC : 0xFF8E9AA8
            pBrushDot := GdipHelper.CreateSolidBrush(dotColor)
            GdipHelper.FillEllipse(G, pBrushDot, px - 3.5, py - 3.5, 7.0, 7.0)
            GdipHelper.DeleteBrush(pBrushDot)

            if (isOutside) {
                pPenRing := GdipHelper.CreatePen(0x8800FFCC, 1.2)
                GdipHelper.DrawEllipse(G, pPenRing, px - 6.0, py - 6.0, 12.0, 12.0)
                GdipHelper.DeletePen(pPenRing)
            }

            ; 6. Drift / Magnitude Value under scope
            statusText := isOutside ? ("ACTIVE: " . Format("{:0.2f}", mag)) : ("DEAD: " . Format("{:0.2f}", mag))
            textColor := isOutside ? 0xFF00FFCC : 0xFF8E9AA8
            GdipHelper.DrawString(G, statusText, "Consolas", 7.5, false, textColor, cx - 50, cy + r + 4, 100, 14, 1)
        }

        ; Push bitmap to Picture control
        DllCall("user32\SendMessage", "Ptr", this.PicRadar.Hwnd, "UInt", 0x0172, "Ptr", 0, "Ptr", this.RadarHBitmap)
    }

    static OnSaveClick(*) {
        try {
            ConfigManager.InvertVerticalMouse := this.ChkInvertMouse.Value ? 1 : 0
            ConfigManager.Deadzone := Float(this.SldDeadzone.Value / 100.0)
            ConfigManager.AC_Sensitivity := Integer(this.SldACSens.Value)
            ConfigManager.Battery_Sensitivity := Integer(this.SldBatSens.Value)
            ConfigManager.ScrollSpeed := Integer(this.SldScrollSpeed.Value)
            ConfigManager.TriggerThreshold := Integer(this.SldTriggerThresh.Value)
            ConfigManager.AC_DesktopMs := Integer(this.SldACPolling.Value)
            ConfigManager.Battery_DesktopMs := Integer(this.SldBatPolling.Value)
            ConfigManager.IdleMs := Integer(this.SldIdlePolling.Value)
            ConfigManager.AC_TimeoutMinutes := Integer(this.SldACTimeout.Value)
            ConfigManager.Battery_TimeoutMinutes := Integer(this.SldBatTimeout.Value)
            ConfigManager.LBHoldThresholdMs := Integer(this.SldHoldThresh.Value)
            ConfigManager.MultiPressWindowMs := Integer(this.SldMultiPress.Value)

            ; Persist to Settings.ini
            ConfigManager.SaveSetting("Controller", "Deadzone", Format("{:0.2f}", ConfigManager.Deadzone))
            ConfigManager.SaveSetting("Controller", "TriggerThreshold", ConfigManager.TriggerThreshold)
            ConfigManager.SaveSetting("Controller", "InvertVerticalMouse", ConfigManager.InvertVerticalMouse)
            ConfigManager.SaveSetting("Controller", "LBHoldThresholdMs", ConfigManager.LBHoldThresholdMs)
            ConfigManager.SaveSetting("Controller", "MultiPressWindowMs", ConfigManager.MultiPressWindowMs)

            ConfigManager.SaveSetting("Mouse", "AC_Sensitivity", ConfigManager.AC_Sensitivity)
            ConfigManager.SaveSetting("Mouse", "Battery_Sensitivity", ConfigManager.Battery_Sensitivity)
            ConfigManager.SaveSetting("Mouse", "ScrollSpeed", ConfigManager.ScrollSpeed)

            ConfigManager.SaveSetting("Polling", "AC_DesktopMs", ConfigManager.AC_DesktopMs)
            ConfigManager.SaveSetting("Polling", "Battery_DesktopMs", ConfigManager.Battery_DesktopMs)
            ConfigManager.SaveSetting("Polling", "IdleMs", ConfigManager.IdleMs)

            ConfigManager.SaveSetting("Inactivity", "AC_TimeoutMinutes", ConfigManager.AC_TimeoutMinutes)
            ConfigManager.SaveSetting("Inactivity", "Battery_TimeoutMinutes", ConfigManager.Battery_TimeoutMinutes)

            ; Persist Radial Menu Slots
            Loop 4 {
                slotIdx := A_Index
                lblVal := this.EditRadialLabels[slotIdx].Value
                pthVal := this.EditRadialPaths[slotIdx].Value
                ConfigManager.SaveSetting("RadialMenu", "Item" . slotIdx . "_Label", lblVal)
                ConfigManager.SaveSetting("RadialMenu", "Item" . slotIdx . "_Path", pthVal)
            }
            ConfigManager.LoadSettings()
            RadialMenu.LoadFromConfig()

            PollingManager.UpdateSchedule()
            PowerManager.TrimWorkingSet()
            Notifications.Show("Configuration Saved Successfully", 2000, "00FFCC", "CONFIG // SAVED")
            this.Hide()
        } catch as err {
            Notifications.Show("Save Failed: " . err.Message, 3000, "FF3366", "ERROR")
        }
    }

    static CreateBrowseHandler(slotIdx) {
        return (ctrl, *) => this.OnBrowseSlot(slotIdx)
    }

    static OnBrowseSlot(slotIdx) {
        selected := FileSelect(1, , "Select Application or Shortcut for Slot " . slotIdx, "Applications (*.lnk; *.exe; *.bat; *.url)")
        if (selected != "") {
            this.EditRadialPaths[slotIdx].Value := selected
            SplitPath(selected, , , &ext, &bareName)
            currLbl := this.EditRadialLabels[slotIdx].Value
            if (currLbl == "" || InStr(currLbl, "Slot") || InStr(currLbl, "Item")) {
                this.EditRadialLabels[slotIdx].Value := bareName
            }
        }
    }

    static OnClose(*) {
        this.Hide()
        StateManager.SetSettingsOpen(false)
        PowerManager.TrimWorkingSet()
    }

    static OnStateChanged(eventType, arg1, arg2) {
        if (eventType == "SettingsChanged") {
            if (arg1)
                this.Show()
            else
                this.Hide()
        }
        else if (eventType == "ModeChanged" || eventType == "PowerChanged" || eventType == "ControllerChanged") {
            this.SyncValuesFromConfig()
            this.UpdateLiveStatus()
        }
    }
}
