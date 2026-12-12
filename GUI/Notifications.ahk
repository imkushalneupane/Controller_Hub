#Requires AutoHotkey v2.0

class Notifications {
    static ToastGui := 0
    static TextCtrl := 0
    static SubCtrl := 0
    static LeftModeBar := 0
    static PowerDot := 0
    static PowerDotSub := 0
    static DismissTimer := 0

    static ToastW := 350
    static ToastH := 66
    static CornerRadius := 12

    ; Operating Mode Colors (Left Indicator Bar):
    ; Desktop Mode: Vibrant Neon Mint / Cyan (00FFCC)
    ; Idle Mode: Minimal Slate Steel (6B7280)
    static ModeColors := Map(
        "Desktop", "00FFCC",
        "Idle",    "6B7280"
    )

    ; Power Profile Colors (Right Circular Gauge / Dots):
    ; AC Power: Cyber Blue (00B4D8)
    ; Battery Power: Warm Amber / Gold (FFAA00)
    static PowerColors := Map(
        "AC",      "00B4D8",
        "Battery", "FFAA00"
    )

    static Init() {
        this.DismissTimer := ObjBindMethod(this, "Dismiss")
        this.CreateToastGui()
    }

    static CreateToastGui() {
        if (this.ToastGui != 0)
            return

        ; Layered, frameless, non-stealing popup window
        ; WS_EX_NOACTIVATE (0x08000000), +AlwaysOnTop, -Caption
        this.ToastGui := Gui("+AlwaysOnTop +ToolWindow -Caption +E0x08000000")
        
        ; Dark Translucent background (#0C1017)
        this.ToastGui.BackColor := "0C1017"
        this.ToastGui.MarginX := 0
        this.ToastGui.MarginY := 0

        ; -------------------------------------------------------------
        ; 1. LEFT SIDE: Operating Mode Pillar Bar (4px wide)
        ; -------------------------------------------------------------
        this.LeftModeBar := this.ToastGui.AddProgress("x0 y0 w4 h" . this.ToastH . " Background00FFCC c00FFCC", 100)

        ; -------------------------------------------------------------
        ; 2. CENTER CONTENT: Message Text & Sub-Badge
        ; -------------------------------------------------------------
        this.ToastGui.SetFont("s9 bold cF0F6FC", "Segoe UI Variable Text")
        this.TextCtrl := this.ToastGui.AddText("x18 y12 w265 h22 +0x200 BackgroundTrans", "Notification")

        this.ToastGui.SetFont("s7 c7D8590", "Segoe UI Variable Small")
        this.SubCtrl := this.ToastGui.AddText("x18 y34 w265 h16 +0x200 BackgroundTrans", "CONTROLLER HUB // SYSTEM")

        ; -------------------------------------------------------------
        ; 3. RIGHT SIDE: Power Status Jewel Indicator
        ; -------------------------------------------------------------
        ; Power circular badge progress indicator (14x14)
        dotX := this.ToastW - 38
        dotY := 18
        this.PowerDot := this.ToastGui.AddProgress("x" . dotX . " y" . dotY . " w14 h14 Background00B4D8 c00B4D8", 100)
        
        ; Apply circular region to make the power indicator a glowing round dot
        hDotRgn := DllCall("gdi32\CreateEllipticRgn", "Int", 0, "Int", 0, "Int", 14, "Int", 14, "Ptr")
        DllCall("user32\SetWindowRgn", "Ptr", this.PowerDot.Hwnd, "Ptr", hDotRgn, "Int", 1)

        ; Power text label below dot (e.g. "AC" or "BAT")
        this.ToastGui.SetFont("s6 bold c8B949E", "Consolas")
        this.PowerDotSub := this.ToastGui.AddText("x" . (dotX - 10) . " y" . (dotY + 18) . " w34 h14 Center BackgroundTrans", "AC")

        ; Apply smooth rounded corners to the whole notification window
        hRgn := DllCall("gdi32\CreateRoundRectRgn", "Int", 0, "Int", 0, "Int", this.ToastW, "Int", this.ToastH, "Int", this.CornerRadius, "Int", this.CornerRadius, "Ptr")
        DllCall("user32\SetWindowRgn", "Ptr", this.ToastGui.Hwnd, "Ptr", hRgn, "Int", 1)

        ; Set dark translucent window alpha (90% opacity = 230 / 255)
        WinSetTransparent(230, this.ToastGui.Hwnd)
    }

    static Show(message, durationMs := 2400, modeColor := "", subBadge := "", powerColor := "") {
        if (this.ToastGui == 0)
            this.CreateToastGui()

        this.TextCtrl.Value := message

        ; Determine active mode and power state
        currMode := StateManager.CurrentMode
        currPower := StateManager.CurrentPowerProfile

        ; Left Side Indicator: Operating Mode
        if (modeColor == "") {
            modeColor := this.ModeColors.Has(currMode) ? this.ModeColors[currMode] : "00FFCC"
        }
        this.LeftModeBar.Opt("Background" . modeColor . " c" . modeColor)

        ; Right Side Indicator: Power Profile (Circular Jewel Dot + Label)
        if (powerColor == "") {
            powerColor := this.PowerColors.Has(currPower) ? this.PowerColors[currPower] : "00B4D8"
        }
        this.PowerDot.Opt("Background" . powerColor . " c" . powerColor)
        this.PowerDotSub.Value := (currPower == "Battery") ? "BAT" : "AC"
        this.PowerDotSub.SetFont("s6 bold c" . powerColor, "Consolas")

        ; Sub-badge
        if (subBadge == "")
            subBadge := "MODE: " . StrUpper(currMode) . " // " . StrUpper(currPower)
        this.SubCtrl.Value := subBadge

        ; Position in bottom-right screen corner with generous margins
        xPos := A_ScreenWidth - this.ToastW - 32
        yPos := A_ScreenHeight - this.ToastH - 60

        this.ToastGui.Show("x" . xPos . " y" . yPos . " w" . this.ToastW . " h" . this.ToastH . " NoActivate")

        ; Auto-dismiss timer
        SetTimer(this.DismissTimer, -durationMs)
    }

    static Dismiss() {
        if (this.ToastGui != 0) {
            try this.ToastGui.Hide()
        }
    }
}
