#Requires AutoHotkey v2.0
#Include "GdipHelper.ahk"

class RadialMenu {
    static RadialGui := 0
    static SelectedIndex := 1
    static ItemCount := 4
    
    ; Physical Canvas Dimensions
    static CanvasSize := 520
    static OuterRadius := 230
    static InnerRadius := 100
    static CenterRadius := 88
    static IconRadius := 165

    ; Pre-rendered Graphics Context Handles
    static hBitmap := 0
    static hdcMem := 0
    static obm := 0
    static pGraphics := 0

    ; Loaded App Bitmaps
    static AppBitmaps := []

    ; Item metadata
    static Items := [
        {
            Label: "Spotify",
            Path: "C:\Users\Acer\AppData\Roaming\Microsoft\Windows\Start Menu\Programs\Spotify.lnk",
            IconPath: "Assets\spotify.png",
            Desc: "MUSIC & AUDIO",
            ThemeColor: 0xFF1DB954
        },
        {
            Label: "Zen Browser",
            Path: "C:\Users\Acer\AppData\Roaming\Microsoft\Windows\Start Menu\Programs\Zen.lnk",
            IconPath: "Assets\zen.png",
            Desc: "WEB BROWSER",
            ThemeColor: 0xFFFF5E3A
        },
        {
            Label: "File Explorer",
            Path: "C:\Users\Acer\AppData\Roaming\Microsoft\Windows\Start Menu\Programs\File Explorer.lnk",
            IconPath: "Assets\explorer.png",
            Desc: "SYSTEM STORAGE",
            ThemeColor: 0xFF0078D7
        },
        {
            Label: "Stremio",
            Path: "C:\Users\Acer\AppData\Roaming\Microsoft\Windows\Start Menu\Programs\Stremio.lnk",
            IconPath: "Assets\stremio.png",
            Desc: "MEDIA STREAMING",
            ThemeColor: 0xFF9B51E0
        }
    ]

    static Init() {
        GdipHelper.Startup()
        this.LoadFromConfig()
        StateManager.RegisterListener(ObjBindMethod(this, "OnStateChanged"))
    }

    static LoadFromConfig() {
        ConfigManager.LoadSettings()

        defaultThemes := [
            { Desc: "MUSIC & AUDIO", ThemeColor: 0xFF1DB954, DefaultIcon: "Assets\spotify.png" },
            { Desc: "WEB BROWSER", ThemeColor: 0xFFFF5E3A, DefaultIcon: "Assets\zen.png" },
            { Desc: "SYSTEM STORAGE", ThemeColor: 0xFF0078D7, DefaultIcon: "Assets\explorer.png" },
            { Desc: "MEDIA STREAMING", ThemeColor: 0xFF9B51E0, DefaultIcon: "Assets\stremio.png" }
        ]

        Loop 4 {
            idx := A_Index
            if (idx <= ConfigManager.RadialItems.Length) {
                this.Items[idx].Label := ConfigManager.RadialItems[idx].Label
                this.Items[idx].Path := ConfigManager.RadialItems[idx].Path
            }

            ; Auto-detect icon
            icon := this.ResolveIcon(this.Items[idx].Label, this.Items[idx].Path, defaultThemes[idx].DefaultIcon)
            this.Items[idx].IconPath := icon
            this.Items[idx].Desc := defaultThemes[idx].Desc
            this.Items[idx].ThemeColor := defaultThemes[idx].ThemeColor
        }

        ; Reload preloaded bitmaps if GUI already instantiated
        if (this.RadialGui != 0) {
            this.ReloadBitmaps()
        }
    }

    static ResolveIcon(label, path, fallback) {
        lbl := StrLower(label)
        pth := StrLower(path)

        if (InStr(lbl, "spot") || InStr(pth, "spot"))
            return "Assets\spotify.png"
        if (InStr(lbl, "zen") || InStr(pth, "zen") || InStr(lbl, "brow") || InStr(pth, "chrome") || InStr(pth, "firefox") || InStr(pth, "brave") || InStr(pth, "msedge"))
            return "Assets\zen.png"
        if (InStr(lbl, "explor") || InStr(pth, "explor") || InStr(lbl, "file") || InStr(lbl, "this pc"))
            return "Assets\explorer.png"
        if (InStr(lbl, "strem") || InStr(pth, "strem") || InStr(lbl, "vlc") || InStr(pth, "vlc") || InStr(lbl, "mpv") || InStr(pth, "mpv") || InStr(lbl, "media"))
            return "Assets\stremio.png"

        if FileExist(fallback)
            return fallback
        return "Assets\explorer.png"
    }

    static ReloadBitmaps() {
        for pBmp in this.AppBitmaps {
            if (pBmp != 0)
                GdipHelper.DisposeImage(pBmp)
        }
        this.AppBitmaps := []
        for item in this.Items {
            pBmp := GdipHelper.LoadBitmap(item.IconPath)
            this.AppBitmaps.Push(pBmp)
        }
    }

    static BuildGui() {
        if (this.RadialGui != 0)
            return

        ; True Layered Transparent Window (+E0x80000 = WS_EX_LAYERED)
        ; +E0x08000000 = WS_EX_NOACTIVATE, +AlwaysOnTop, -Caption
        this.RadialGui := Gui("+AlwaysOnTop +ToolWindow -Caption +E0x80000 +E0x08000000")

        ; Create GDI+ 32-bit ARGB Memory Surface
        GdipHelper.CreateDIBSection(this.CanvasSize, this.CanvasSize, &hbm, &hdc, &obm)
        this.hBitmap := hbm
        this.hdcMem := hdc
        this.obm := obm
        this.pGraphics := GdipHelper.GraphicsFromHDC(this.hdcMem)

        ; Preload icon bitmaps
        this.AppBitmaps := []
        for item in this.Items {
            pBmp := GdipHelper.LoadBitmap(item.IconPath)
            this.AppBitmaps.Push(pBmp)
        }
    }

    static Show() {
        if (this.RadialGui == 0)
            this.BuildGui()

        this.SelectedIndex := 1

        ; Calculate perfect screen center
        posX := Integer((A_ScreenWidth - this.CanvasSize) / 2)
        posY := Integer((A_ScreenHeight - this.CanvasSize) / 2)

        ; Show the window container (zero-size initial, positioned correctly)
        this.RadialGui.Show("x" . posX . " y" . posY . " w" . this.CanvasSize . " h" . this.CanvasSize . " NoActivate")

        ; Render initial frame
        this.RenderHUD()
    }

    static Hide() {
        if (this.RadialGui != 0) {
            try this.RadialGui.Hide()
        }
    }

    static RenderHUD() {
        if (this.pGraphics == 0)
            return

        G := this.pGraphics
        size := this.CanvasSize
        cx := size / 2.0
        cy := size / 2.0

        ; 1. Clear complete canvas with full transparency (Alpha = 0)
        GdipHelper.GraphicsClear(G, 0x00000000)

        ; 2. Outer Ambient Glow Ring (Subtle translucent border)
        pPenOuter := GdipHelper.CreatePen(0x33FFFFFF, 1.5)
        outerD := this.OuterRadius * 2.0
        GdipHelper.DrawEllipse(G, pPenOuter, cx - this.OuterRadius, cy - this.OuterRadius, outerD, outerD)
        GdipHelper.DeletePen(pPenOuter)

        ; 3. Draw 4 Pie Wedges (Slices) with Tiny Gaps
        ; Full sector span is 90 deg. We leave a 3.0 deg gap between adjacent slices:
        ; gapDeg := 3.0, halfGap := 1.5 deg
        ; Top (Spotify):    center at 270 deg -> 226.5 to 313.5 (start: 226.5, sweep: 87.0)
        ; Right (Zen):       center at 0 deg   -> 316.5 to 43.5  (start: 316.5, sweep: 87.0)
        ; Bottom (Explorer): center at 90 deg  -> 46.5 to 133.5  (start: 46.5,  sweep: 87.0)
        ; Left (Stremio):    center at 180 deg -> 136.5 to 223.5 (start: 136.5, sweep: 87.0)
        sliceStarts := [226.5, 316.5, 46.5, 136.5]
        sweepA := 87.0
        piVal := 3.141592653589793

        Loop this.ItemCount {
            idx := A_Index
            startA := sliceStarts[idx]
            isSelected := (idx == this.SelectedIndex)

            ; Draw filled pie slice
            ; Unselected: Dark translucent charcoal (Alpha ~160, #10141D)
            ; Selected: Glowing illuminated translucent slate/cyan (Alpha ~210, #1A324A)
            sliceColor := isSelected ? 0xD21A3854 : 0xA5101520
            pBrushSlice := GdipHelper.CreateSolidBrush(sliceColor)
            GdipHelper.FillPie(G, pBrushSlice, cx - this.OuterRadius, cy - this.OuterRadius, outerD, outerD, startA, sweepA)
            GdipHelper.DeleteBrush(pBrushSlice)

            ; Slice boundary divider lines with rounded appearance
            pPenLine := GdipHelper.CreatePen(isSelected ? 0xCC00FFCC : 0x33FFFFFF, isSelected ? 2.0 : 1.2)
            GdipHelper.DrawPie(G, pPenLine, cx - this.OuterRadius, cy - this.OuterRadius, outerD, outerD, startA, sweepA)
            GdipHelper.DeletePen(pPenLine)

            ; Draw App Icon in Slice
            ; Icon center positions:
            ; Top: -90 deg (-pi/2)
            ; Right: 0 deg (0)
            ; Bottom: 90 deg (pi/2)
            ; Left: 180 deg (pi)
            iconAngleRad := ((idx - 1) * 90.0 - 90.0) * (piVal / 180.0)
            iconX := cx + (this.IconRadius * Cos(iconAngleRad)) - 18.0
            iconY := cy + (this.IconRadius * Sin(iconAngleRad)) - 26.0

            if (idx <= this.AppBitmaps.Length && this.AppBitmaps[idx] != 0) {
                GdipHelper.DrawImage(G, this.AppBitmaps[idx], iconX, iconY, 36.0, 36.0)
            }

            ; App Title Text below icon
            lblX := cx + (this.IconRadius * Cos(iconAngleRad)) - 60.0
            lblY := iconY + 38.0
            textColor := isSelected ? 0xFF00FFCC : 0xFFCAD2DB
            GdipHelper.DrawString(G, this.Items[idx].Label, "Segoe UI Variable Text", 9.5, isSelected, textColor, lblX, lblY, 120.0, 20.0, 1)
        }

        ; 4. Inner Ring Cutout (Donut center gap)
        ; Clear inner circle to full transparency to create the real donut cutout
        innerD := this.InnerRadius * 2.0
        ; Setting CompositingMode to SourceCopy (1) punches a true transparent hole!
        DllCall("gdiplus\GdipSetCompositingMode", "Ptr", G, "Int", 1)
        pBrushClear := GdipHelper.CreateSolidBrush(0x00000000)
        GdipHelper.FillEllipse(G, pBrushClear, cx - this.InnerRadius, cy - this.InnerRadius, innerD, innerD)
        GdipHelper.DeleteBrush(pBrushClear)
        ; Restore CompositingMode to SourceOver (0)
        DllCall("gdiplus\GdipSetCompositingMode", "Ptr", G, "Int", 0)

        ; Inner ring subtle border
        pPenInner := GdipHelper.CreatePen(0x44FFFFFF, 1.5)
        GdipHelper.DrawEllipse(G, pPenInner, cx - this.InnerRadius, cy - this.InnerRadius, innerD, innerD)
        GdipHelper.DeletePen(pPenInner)

        ; 5. Center Floating HUD Dial (Core)
        centerD := this.CenterRadius * 2.0
        ; Dark glass core fill (Alpha 235, #0B0E14)
        pBrushCenter := GdipHelper.CreateSolidBrush(0xEB0B0E14)
        GdipHelper.FillEllipse(G, pBrushCenter, cx - this.CenterRadius, cy - this.CenterRadius, centerD, centerD)
        GdipHelper.DeleteBrush(pBrushCenter)

        ; Center glowing accent border (Selected App Theme Color)
        selectedItem := this.Items[this.SelectedIndex]
        pPenCenterBorder := GdipHelper.CreatePen(selectedItem.ThemeColor, 2.0)
        GdipHelper.DrawEllipse(G, pPenCenterBorder, cx - this.CenterRadius, cy - this.CenterRadius, centerD, centerD)
        GdipHelper.DeletePen(pPenCenterBorder)

        ; Center App Icon (Large 40x40)
        if (this.SelectedIndex <= this.AppBitmaps.Length && this.AppBitmaps[this.SelectedIndex] != 0) {
            GdipHelper.DrawImage(G, this.AppBitmaps[this.SelectedIndex], cx - 20.0, cy - 58.0, 40.0, 40.0)
        }

        ; Center App Title
        GdipHelper.DrawString(G, StrUpper(selectedItem.Label), "Segoe UI Variable Display", 11.5, true, 0xFFFFFFFF, cx - 80.0, cy - 14.0, 160.0, 24.0, 1)

        ; Center App Category / Description
        GdipHelper.DrawString(G, selectedItem.Desc, "Segoe UI Variable Text", 8.0, true, selectedItem.ThemeColor, cx - 80.0, cy + 12.0, 160.0, 18.0, 1)

        ; Action prompt
        GdipHelper.DrawString(G, "[A] LAUNCH   [B] EXIT", "Segoe UI", 7.5, false, 0xFF8B949E, cx - 80.0, cy + 32.0, 160.0, 16.0, 1)

        ; 6. Push Bitmapped Buffer to Layered Window with Per-Pixel Alpha!
        posX := Integer((A_ScreenWidth - size) / 2)
        posY := Integer((A_ScreenHeight - size) / 2)
        GdipHelper.UpdateLayeredWindow(this.RadialGui.Hwnd, this.hdcMem, posX, posY, size, size, 255)
    }

    static ProcessInput() {
        ; Analog stick navigation
        rx := InputProcessor.RightStickX
        ry := InputProcessor.RightStickY
        mag := Sqrt((rx * rx) + (ry * ry))

        if (mag < 0.35) {
            rx := InputProcessor.LeftStickX
            ry := InputProcessor.LeftStickY
            mag := Sqrt((rx * rx) + (ry * ry))
        }

        if (mag >= 0.35) {
            piVal := 3.141592653589793
            stickAngle := DllCall("msvcrt\atan2", "Double", -ry, "Double", rx, "Cdecl Double")

            bestIdx := 1
            bestDiff := 999.0

            Loop this.ItemCount {
                itemAngle := (2 * piVal * (A_Index - 1) / this.ItemCount) - (piVal / 2)
                diff := Abs(stickAngle - itemAngle)
                if (diff > piVal)
                    diff := (2 * piVal) - diff
                if (diff < bestDiff) {
                    bestDiff := diff
                    bestIdx := A_Index
                }
            }

            if (bestIdx != this.SelectedIndex) {
                this.SelectedIndex := bestIdx
                this.RenderHUD()
            }
        }

        ; D-Pad navigation
        if InputProcessor.IsPressed(XInput.DPAD_UP) {
            this.SelectedIndex := 1
            this.RenderHUD()
        } else if InputProcessor.IsPressed(XInput.DPAD_RIGHT) {
            this.SelectedIndex := 2
            this.RenderHUD()
        } else if InputProcessor.IsPressed(XInput.DPAD_DOWN) {
            this.SelectedIndex := 3
            this.RenderHUD()
        } else if InputProcessor.IsPressed(XInput.DPAD_LEFT) {
            this.SelectedIndex := 4
            this.RenderHUD()
        }

        ; Button A: Launch
        if InputProcessor.IsPressed(XInput.A) {
            this.ExecuteSelection()
        }

        ; Button B: Dismiss
        if InputProcessor.IsPressed(XInput.B) {
            StateManager.SetRadialMenuOpen(false)
        }
    }

    static ExecuteSelection() {
        if (this.SelectedIndex >= 1 && this.SelectedIndex <= this.Items.Length) {
            target := this.Items[this.SelectedIndex]
            try {
                Run(target.Path)
                Notifications.Show("Launched: " . target.Label)
            } catch as err {
                Notifications.Show("Failed to launch: " . target.Label)
            }
        }
        StateManager.SetRadialMenuOpen(false)
    }

    static OnStateChanged(eventType, arg1, arg2) {
        if (eventType == "RadialChanged") {
            if (arg1)
                this.Show()
            else
                this.Hide()
        }
    }
}
