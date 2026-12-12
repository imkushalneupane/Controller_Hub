#Requires AutoHotkey v2.0

class InputMapper {
    ; Sub-pixel Mouse Movement Accumulators
    static MouseAccumX := 0.0
    static MouseAccumY := 0.0

    ; Adaptive EMA Smoothing Filter State
    static FilteredX := 0.0
    static FilteredY := 0.0

    ; Scroll Accumulator (Vertical and Horizontal)
    static ScrollAccumY := 0.0
    static ScrollAccumX := 0.0
    static ScrollHoldStartTick := 0

    ; LB Hold vs Tap State
    static LbDownTick := 0
    static LbHandledAsHold := false

    ; A Button State (Tap: Media Play/Pause or Alt-Tab Select, Hold: Windows Touch Keyboard)
    static ADownTick := 0
    static AHandledAsHold := false

    ; B Button State (Tap: Toggle Alt-Tab, Hold: Win+D)
    static AltTabActive := false
    static BDownTick := 0
    static BHoldDetected := false
    static BHoldThresholdMs := 400

    ; Y Button State (Tap: f, Double Tap: Toggle Dpad Mode, Hold: F11 Fullscreen)
    static YDownTick := 0
    static YHandledAsHold := false
    static YTapCount := 0
    static YSinglePressTimer := 0

    ; X Button State (Tap: Mute, Double Tap: Ctrl+W, Hold: Alt+F4)
    static XDownTick := 0
    static XHandledAsHold := false
    static XTapCount := 0
    static XSinglePressTimer := 0

    ; Back Button State & Chords (Tap: XButton1, Hold: Modifier)
    static BackDownTick := 0
    static BackChordTriggered := false
    static BackStickLatched := false

    ; Start Button State & Chords (Tap: XButton2, Hold: Modifier)
    static StartDownTick := 0
    static StartChordTriggered := false
    static DesktopSwitchLatched := false

    ; Left Stick Click State (Tap: Esc, Hold: Prev Track)
    static LsDownTick := 0
    static LsHandledAsHold := false

    ; Right Stick Click State (Tap: Enter, Hold: Next Track)
    static RsDownTick := 0
    static RsHandledAsHold := false

    ; Trigger Repeat State
    static LtHoldTick := 0
    static RtHoldTick := 0
    static NextLtRepeatTick := 0
    static NextRtRepeatTick := 0

    static Init() {
        this.XSinglePressTimer := ObjBindMethod(this, "OnXSinglePressExpire")
        this.YSinglePressTimer := ObjBindMethod(this, "OnYSinglePressExpire")
        this.Reset()
    }

    static ProcessDesktopInput() {
        ; 1. Mouse Movement (Right Stick)
        this.ProcessMouseMovement()

        ; 2. Vertical & Horizontal Wheel Scrolling (Left Stick)
        this.ProcessMouseScroll()

        ; 3. Bumpers (RB = Left Click, LB = Right Click Tap / Radial Menu Hold)
        this.ProcessBumpers()

        ; 4. Navigation Buttons (Back, Start) & Stick Clicks (LS, RS)
        this.ProcessNavigationButtons()

        ; 5. Face Buttons (A, B, X, Y)
        this.ProcessFaceButtons()

        ; 6. Triggers (LT = Volume Down, RT = Volume Up)
        this.ProcessTriggers()

        ; 7. D-Pad (Arrow Keys)
        this.ProcessDpad()
    }

    static ProcessMouseMovement() {
        ; Do not move mouse while Alt-Tab is active OR while Back is held (Directional chords)
        if (this.AltTabActive || this.BackDownTick > 0 || InputProcessor.IsHeld(XInput.BACK))
            return

        rx := InputProcessor.RightStickX
        ry := InputProcessor.RightStickY

        if (rx == 0.0 && ry == 0.0) {
            ; When stick returns to center: reset smoothing filter and accumulators immediately
            ; so there is zero sliding, drifting, or latency upon stopping
            this.FilteredX := 0.0
            this.FilteredY := 0.0
            this.MouseAccumX := 0.0
            this.MouseAccumY := 0.0
            return
        }

        ; Sensitivity according to current power profile
        sens := (StateManager.CurrentPowerProfile == "AC")
            ? ConfigManager.AC_Sensitivity
            : ConfigManager.Battery_Sensitivity

        ; Calculate radial magnitude (0.0 to 1.0)
        mag := Sqrt((rx * rx) + (ry * ry))

        ; Non-linear acceleration curve: smooth and precise near center, fast at full tilt
        curve := (mag ** 1.35)

        ; Right Trigger Turbo Speed Control:
        ; When moving right stick AND holding Right Trigger (and NOT holding Start chord):
        ; RT acts as a speed multiplier (up to 3.0x speed based on trigger depth)
        isStartHeld := (this.StartDownTick > 0 || InputProcessor.IsHeld(XInput.START))
        turboMultiplier := 1.0
        if (!isStartHeld && InputProcessor.RightTrigger >= ConfigManager.TriggerThreshold) {
            rtFraction := InputProcessor.RightTrigger / 255.0
            turboMultiplier += (rtFraction * 2.0) ; 1.0x to 3.0x speed boost!
        }

        ; Normalized direction components
        normX := rx / mag
        normY := ry / mag

        ; Scale by curve, power profile sensitivity, and turbo multiplier
        scaledSpeed := curve * sens * turboMultiplier

        deltaX := normX * scaledSpeed
        deltaY := -normY * scaledSpeed ; Windows screen Y coordinates are inverted (0 at top, positive downwards)

        ; Invert Y if user configured flight-style inversion
        if (ConfigManager.InvertVerticalMouse)
            deltaY := -deltaY

        ; --- Adaptive Exponential Moving Average (EMA) Jitter Filter ---
        ; Eliminates analog potentiometer noise and hand micro-tremors near center.
        ; Dynamic alpha:
        ; - Low speed / micro-aiming (mag -> 0): alpha ~ 0.35 (strong filter, smooth precision)
        ; - Full tilt / flick (mag -> 1.0): alpha ~ 0.85 (near instant 1:1 raw tracking)
        alpha := 0.35 + (mag * 0.50)
        this.FilteredX := (alpha * deltaX) + ((1.0 - alpha) * this.FilteredX)
        this.FilteredY := (alpha * deltaY) + ((1.0 - alpha) * this.FilteredY)

        ; Sub-pixel accumulation on the smoothed velocity to avoid dropping micro-movements
        this.MouseAccumX += this.FilteredX
        this.MouseAccumY += this.FilteredY

        moveX := Integer(this.MouseAccumX)
        moveY := Integer(this.MouseAccumY)

        if (moveX != 0 || moveY != 0) {
            this.MouseAccumX -= moveX
            this.MouseAccumY -= moveY
            ; MOUSEEVENTF_MOVE = 0x0001
            DllCall("user32\mouse_event", "UInt", 0x0001, "Int", moveX, "Int", moveY, "UInt", 0, "Ptr", 0)
        }
    }

    static ProcessMouseScroll() {
        ; Suspend scrolling while Alt-Tab is active OR while Start is held (Virtual Desktop chord)
        if (this.AltTabActive || this.StartDownTick > 0 || InputProcessor.IsHeld(XInput.START))
            return

        lx := InputProcessor.LeftStickX
        ly := InputProcessor.LeftStickY

        if (lx == 0.0 && ly == 0.0) {
            this.ScrollAccumX := 0.0
            this.ScrollAccumY := 0.0
            this.ScrollHoldStartTick := 0
            return
        }

        ; Left Trigger Turbo Scroll Speed Control:
        ; When moving left stick AND holding Left Trigger:
        ; LT acts as scroll speed multiplier (up to 3.0x based on trigger depth)
        turboMultiplier := 1.0
        if (InputProcessor.LeftTrigger >= ConfigManager.TriggerThreshold) {
            ltFraction := InputProcessor.LeftTrigger / 255.0
            turboMultiplier += (ltFraction * 2.0) ; 1.0x to 3.0x scroll speed!
        }

        ; --- Vertical Wheel Scroll (MOUSEEVENTF_WHEEL = 0x0800) ---
        if (ly != 0.0) {
            ; Progressive Scroll Acceleration:
            ; Starts gentle at 1.0x for precision 1-line stepping (first 400ms).
            ; Holding stick deflected for >400ms smoothly ramps speed up to 2.5x over 1.2s.
            if (this.ScrollHoldStartTick == 0) {
                this.ScrollHoldStartTick := A_TickCount
            }
            heldDuration := A_TickCount - this.ScrollHoldStartTick
            progressiveMult := 1.0
            if (heldDuration > 400) {
                progressFraction := Min(1.0, (heldDuration - 400) / 1200.0)
                progressiveMult := 1.0 + (progressFraction * 1.5) ; 1.0x to 2.5x smooth ramp
            }

            ; Invert Y for standard natural wheel direction
            this.ScrollAccumY += ly * ConfigManager.ScrollSpeed * 32.0 * progressiveMult * turboMultiplier

            if (Abs(this.ScrollAccumY) >= 120.0) {
                stepsY := Integer(this.ScrollAccumY / 120.0)
                wheelDeltaY := stepsY * 120
                this.ScrollAccumY -= wheelDeltaY
                DllCall("user32\mouse_event", "UInt", 0x0800, "Int", 0, "Int", 0, "UInt", wheelDeltaY, "Ptr", 0)
            }
        } else {
            this.ScrollAccumY := 0.0
            this.ScrollHoldStartTick := 0
        }

        ; --- Horizontal Wheel Scroll (MOUSEEVENTF_HWHEEL = 0x01000) ---
        if (lx != 0.0) {
            this.ScrollAccumX += lx * ConfigManager.ScrollSpeed * 32.0 * turboMultiplier

            if (Abs(this.ScrollAccumX) >= 120.0) {
                stepsX := Integer(this.ScrollAccumX / 120.0)
                wheelDeltaX := stepsX * 120
                this.ScrollAccumX -= wheelDeltaX
                DllCall("user32\mouse_event", "UInt", 0x01000, "Int", 0, "Int", 0, "UInt", wheelDeltaX, "Ptr", 0)
            }
        } else {
            this.ScrollAccumX := 0.0
        }
    }

    static ProcessBumpers() {
        isStartHeld := (this.StartDownTick > 0 || InputProcessor.IsHeld(XInput.START))

        ; RB: Left Mouse Click
        if InputProcessor.IsPressed(XInput.RIGHT_SHOULDER) {
            SendInput("{LButton down}")
        }
        if InputProcessor.IsReleased(XInput.RIGHT_SHOULDER) {
            SendInput("{LButton up}")
        }

        ; --- Start (Hold) + LB: Close Windows Magnifier (Win + Esc) ---
        if (isStartHeld) {
            if (InputProcessor.IsPressed(XInput.LEFT_SHOULDER) || (InputProcessor.IsHeld(XInput.LEFT_SHOULDER) && !this.StartChordTriggered)) {
                this.StartChordTriggered := true
                this.LbDownTick := 0
                this.LbHandledAsHold := true
                SendInput("#{Esc}") ; Exit Windows Magnifier
            }
            return
        }

        ; LB: Tap for Right Click, Hold for Radial Menu
        if InputProcessor.IsPressed(XInput.LEFT_SHOULDER) {
            this.LbDownTick := A_TickCount
            this.LbHandledAsHold := false
        }

        if InputProcessor.IsHeld(XInput.LEFT_SHOULDER) {
            if (!this.LbHandledAsHold && this.LbDownTick > 0) {
                elapsed := A_TickCount - this.LbDownTick
                if (elapsed >= ConfigManager.LBHoldThresholdMs) {
                    this.LbHandledAsHold := true
                    ; Open Radial Menu
                    StateManager.SetRadialMenuOpen(true)
                }
            }
        }

        if InputProcessor.IsReleased(XInput.LEFT_SHOULDER) {
            if (!this.LbHandledAsHold && this.LbDownTick > 0) {
                ; Was a tap -> emit Right Click
                SendInput("{RButton}")
            }
            this.LbDownTick := 0
            this.LbHandledAsHold := false
        }
    }

    static ProcessFaceButtons() {
        ; Check if Back button is held down as chord modifier
        isBackHeld := (this.BackDownTick > 0 || InputProcessor.IsHeld(XInput.BACK))

        if (isBackHeld) {
            ; Back + A: Copy (Ctrl + C)
            if (InputProcessor.IsPressed(XInput.A) || (InputProcessor.IsHeld(XInput.A) && !this.BackChordTriggered)) {
                this.BackChordTriggered := true
                this.ADownTick := 0
                this.AHandledAsHold := true
                SendInput("^c")
                return
            }
            ; Back + X: Cut (Ctrl + X)
            if (InputProcessor.IsPressed(XInput.X) || (InputProcessor.IsHeld(XInput.X) && !this.BackChordTriggered)) {
                this.BackChordTriggered := true
                this.XDownTick := 0
                this.XHandledAsHold := true
                if (this.XSinglePressTimer != 0)
                    SetTimer(this.XSinglePressTimer, 0)
                this.XTapCount := 0
                SendInput("^x")
                return
            }
            ; Back + Y: Paste (Ctrl + V)
            if (InputProcessor.IsPressed(XInput.Y) || (InputProcessor.IsHeld(XInput.Y) && !this.BackChordTriggered)) {
                this.BackChordTriggered := true
                this.YDownTick := 0
                this.YHandledAsHold := true
                if (this.YSinglePressTimer != 0)
                    SetTimer(this.YSinglePressTimer, 0)
                this.YTapCount := 0
                SendInput("^v")
                return
            }
            ; Back + B: Delete (Del key)
            if (InputProcessor.IsPressed(XInput.B) || (InputProcessor.IsHeld(XInput.B) && !this.BackChordTriggered)) {
                this.BackChordTriggered := true
                this.BDownTick := 0
                this.BHoldDetected := true
                SendInput("{Del}")
                return
            }

            ; While Back is held, suppress all standard face button actions
            return
        }

        ; A: Tap = Media Play/Pause (or Alt-Tab Select), Hold (>= 350ms) = Windows Touch Keyboard
        if InputProcessor.IsPressed(XInput.A) {
            this.ADownTick := A_TickCount
            this.AHandledAsHold := false
        }

        if InputProcessor.IsHeld(XInput.A) {
            if (!this.AHandledAsHold && this.ADownTick > 0) {
                elapsed := A_TickCount - this.ADownTick
                if (elapsed >= 350) {
                    this.AHandledAsHold := true
                    this.ToggleTouchKeyboard()
                }
            }
        }

        if InputProcessor.IsReleased(XInput.A) {
            if (!this.AHandledAsHold && this.ADownTick > 0) {
                if (this.AltTabActive) {
                    ; A selects the window: release Alt to commit selection
                    SendInput("{Alt up}")
                    this.AltTabActive := false
                } else {
                    SendInput("{Media_Play_Pause}")
                }
            }
            this.ADownTick := 0
            this.AHandledAsHold := false
        }

        ; B Button: Tap = Toggle Alt-Tab, Hold = Win+D (Show Desktop)
        if InputProcessor.IsPressed(XInput.B) {
            this.BDownTick := A_TickCount
            this.BHoldDetected := false
        }

        if InputProcessor.IsHeld(XInput.B) {
            if (!this.BHoldDetected && this.BDownTick > 0) {
                elapsed := A_TickCount - this.BDownTick
                if (elapsed >= this.BHoldThresholdMs) {
                    this.BHoldDetected := true
                    ; If Alt-Tab switcher was open, close it cleanly first
                    if (this.AltTabActive) {
                        SendInput("{Alt up}")
                        this.AltTabActive := false
                        Sleep(20)
                    }
                    ; Show Desktop
                    SendInput("#d")
                }
            }
        }

        if InputProcessor.IsReleased(XInput.B) {
            if (!this.BHoldDetected && this.BDownTick > 0) {
                ; Was a tap (< 400ms) -> Toggle Alt-Tab state
                if (!this.AltTabActive) {
                    SendInput("{Alt down}")
                    Sleep(20)
                    SendInput("{Tab}")
                    this.AltTabActive := true
                } else {
                    SendInput("{Alt up}")
                    this.AltTabActive := false
                }
            }
            this.BDownTick := 0
            this.BHoldDetected := false
        }

        ; X Button: Tap = Mute Volume, Double Press = Ctrl + W, Hold = Alt + F4
        if InputProcessor.IsPressed(XInput.X) {
            this.XDownTick := A_TickCount
            this.XHandledAsHold := false
        }

        if InputProcessor.IsHeld(XInput.X) {
            if (!this.XHandledAsHold && this.XDownTick > 0) {
                elapsed := A_TickCount - this.XDownTick
                if (elapsed >= 350) {
                    this.XHandledAsHold := true
                    ; Cancel pending single tap timer and reset tap count
                    if (this.XSinglePressTimer != 0)
                        SetTimer(this.XSinglePressTimer, 0)
                    this.XTapCount := 0
                    ; Execute Hold: Alt + F4
                    SendInput("!{F4}")
                }
            }
        }

        if InputProcessor.IsReleased(XInput.X) {
            if (!this.XHandledAsHold && this.XDownTick > 0) {
                ; Released before hold threshold -> Tap!
                this.XTapCount++
                if (this.XTapCount >= 2) {
                    ; Double Press: Ctrl + W (Close Tab / Window)
                    if (this.XSinglePressTimer != 0)
                        SetTimer(this.XSinglePressTimer, 0)
                    this.XTapCount := 0
                    SendInput("^{w}")
                } else {
                    ; Single Tap: wait 220ms to see if second press follows
                    if (this.XSinglePressTimer != 0)
                        SetTimer(this.XSinglePressTimer, -220)
                }
            }
            this.XDownTick := 0
            this.XHandledAsHold := false
        }

        ; Y Button: Tap = f, Double Press = Toggle D-Pad Mode, Hold (>= 350ms) = F11 Fullscreen
        if InputProcessor.IsPressed(XInput.Y) {
            this.YDownTick := A_TickCount
            this.YHandledAsHold := false
        }

        if InputProcessor.IsHeld(XInput.Y) {
            if (!this.YHandledAsHold && this.YDownTick > 0) {
                elapsed := A_TickCount - this.YDownTick
                if (elapsed >= 350) {
                    this.YHandledAsHold := true
                    ; Cancel pending single tap timer and reset tap count
                    if (this.YSinglePressTimer != 0)
                        SetTimer(this.YSinglePressTimer, 0)
                    this.YTapCount := 0
                    ; Y Hold: F11 Fullscreen
                    SendInput("{F11}")
                }
            }
        }

        if InputProcessor.IsReleased(XInput.Y) {
            if (!this.YHandledAsHold && this.YDownTick > 0) {
                ; Released before hold threshold -> Tap!
                this.YTapCount++
                if (this.YTapCount >= 2) {
                    ; Double Press: Toggle D-Pad Mode (Media vs Navigation)
                    if (this.YSinglePressTimer != 0)
                        SetTimer(this.YSinglePressTimer, 0)
                    this.YTapCount := 0
                    this.ToggleDpadMode()
                } else {
                    ; Single Tap: wait 220ms to see if second press follows
                    if (this.YSinglePressTimer != 0)
                        SetTimer(this.YSinglePressTimer, -220)
                }
            }
            this.YDownTick := 0
            this.YHandledAsHold := false
        }
    }

    static OnYSinglePressExpire() {
        if (this.YTapCount == 1) {
            this.YTapCount := 0
            ; Single Y Tap: Send f
            SendInput("{f}")
        }
    }

    static ToggleDpadMode() {
        ; Strictly active in Desktop Mode ("Only in desktop move. no bs in idle mode")
        if (StateManager.CurrentMode != "Desktop")
            return

        newMode := StateManager.ToggleDpadMode()

        ; Distinct tactile haptic feedback
        HapticManager.PlayDpadModeFeedback(newMode)

        ; Non-intrusive on-screen notification
        if (newMode == "Media") {
            Notifications.Show("D-Pad Mode: Media", 1800, "00B4D8", "ARROWS ACTIVE // YOUTUBE & MEDIA")
        } else {
            Notifications.Show("D-Pad Mode: Navigation", 1800, "00FFCC", "SYNTHETIC ARROWS OFF // EXPLORER")
        }
    }

    static OnXSinglePressExpire() {
        if (this.XTapCount == 1) {
            this.XTapCount := 0
            ; Single X Tap: Volume Mute/Unmute
            SendInput("{Volume_Mute}")
        }
    }

    static ProcessNavigationButtons() {
        ; --- Back Button Tracking (Click = XButton1, Hold = Modifier) ---
        if InputProcessor.IsPressed(XInput.BACK) {
            this.BackDownTick := A_TickCount
            this.BackChordTriggered := false
        }

        if InputProcessor.IsReleased(XInput.BACK) {
            ; Instant click (Mouse XButton1) if released without chords triggered
            if (!this.BackChordTriggered && this.BackDownTick > 0) {
                elapsed := A_TickCount - this.BackDownTick
                if (elapsed < 450) {
                    SendInput("{XButton1}")
                }
            }
            this.BackDownTick := 0
            this.BackChordTriggered := false
        }

        ; --- Start Button State Tracking (Click = XButton2, Hold = Modifier) ---
        if InputProcessor.IsPressed(XInput.START) {
            this.StartDownTick := A_TickCount
            this.StartChordTriggered := false
        }

        if InputProcessor.IsReleased(XInput.START) {
            ; Instant click (Mouse XButton2) if released without chords triggered
            if (!this.StartChordTriggered && this.StartDownTick > 0) {
                elapsed := A_TickCount - this.StartDownTick
                if (elapsed < 450) {
                    SendInput("{XButton2}")
                }
            }
            this.StartDownTick := 0
            this.StartChordTriggered := false
        }

        ; Check if Back is currently being held as chord modifier
        isBackHeld := (this.BackDownTick > 0 || InputProcessor.IsHeld(XInput.BACK))

        ; --- Back + Right Stick Directions: System & Shell Shortcuts ---
        ; Stick Up: Win + A (Action Center / Quick Settings)
        ; Stick Right: Ctrl + Win + V (Audio Output Device Switcher)
        ; Stick Down: Alt + A (Quick Action)
        ; Stick Left: Ctrl + T (New Browser Tab)
        if (isBackHeld) {
            rx := InputProcessor.RightStickX
            ry := InputProcessor.RightStickY
            mag := Sqrt((rx * rx) + (ry * ry))

            if (!this.BackStickLatched) {
                if (mag >= 0.55) {
                    this.BackStickLatched := true
                    this.BackChordTriggered := true

                    ; Determine dominant 4-way direction
                    if (Abs(ry) >= Abs(rx)) {
                        if (ry > 0) {
                            ; RS Up: Win + A
                            SendInput("#{a}")
                        } else {
                            ; RS Down: Alt + A
                            SendInput("!a")
                        }
                    } else {
                        if (rx > 0) {
                            ; RS Right: Ctrl + Win + V
                            SendInput("^#v")
                        } else {
                            ; RS Left: Ctrl + T
                            SendInput("^t")
                        }
                    }
                }
            } else {
                ; Re-arm when stick returns close to center
                if (mag < 0.25) {
                    this.BackStickLatched := false
                }
            }
        } else {
            this.BackStickLatched := false
        }

        ; Check if Start is currently being held as chord modifier
        isStartHeld := (this.StartDownTick > 0 || InputProcessor.IsHeld(XInput.START))

        ; --- Start + Left Stick X: Virtual Desktop Switching (Ctrl + Win + Left/Right) ---
        if (isStartHeld) {
            lx := InputProcessor.LeftStickX
            if (!this.DesktopSwitchLatched) {
                if (lx <= -0.55) {
                    this.DesktopSwitchLatched := true
                    this.StartChordTriggered := true
                    SendInput("^#{Left}") ; Switch Desktop Left
                } else if (lx >= 0.55) {
                    this.DesktopSwitchLatched := true
                    this.StartChordTriggered := true
                    SendInput("^#{Right}") ; Switch Desktop Right
                }
            } else {
                ; Re-arm when stick returns close to center
                if (Abs(lx) < 0.25) {
                    this.DesktopSwitchLatched := false
                }
            }
        } else {
            this.DesktopSwitchLatched := false
        }

        ; --- Left Stick Click: Tap = Escape, Hold = Media Backward (Prev), Start + Click = Next Monitor ---
        if InputProcessor.IsPressed(XInput.LEFT_THUMB) {
            if (isStartHeld) {
                ; Chord: Start + LS Click -> Throw active window to next monitor
                this.StartChordTriggered := true
                SendInput("#+{Right}")
                this.LsDownTick := 0
                this.LsHandledAsHold := true
            } else {
                this.LsDownTick := A_TickCount
                this.LsHandledAsHold := false
            }
        }

        if InputProcessor.IsHeld(XInput.LEFT_THUMB) {
            if (!this.LsHandledAsHold && this.LsDownTick > 0) {
                if (A_TickCount - this.LsDownTick >= 350) {
                    this.LsHandledAsHold := true
                    SendInput("{Media_Prev}") ; Hold: Media Backward
                }
            }
        }

        if InputProcessor.IsReleased(XInput.LEFT_THUMB) {
            if (!this.LsHandledAsHold && this.LsDownTick > 0) {
                ; Released before 350ms -> Tap: Escape
                SendInput("{Esc}")
            }
            this.LsDownTick := 0
            this.LsHandledAsHold := false
        }

        ; --- Right Stick Click: Tap = Enter, Hold = Media Forward (Next Track) ---
        if InputProcessor.IsPressed(XInput.RIGHT_THUMB) {
            this.RsDownTick := A_TickCount
            this.RsHandledAsHold := false
        }

        if InputProcessor.IsHeld(XInput.RIGHT_THUMB) {
            if (!this.RsHandledAsHold && this.RsDownTick > 0) {
                if (A_TickCount - this.RsDownTick >= 350) {
                    this.RsHandledAsHold := true
                    SendInput("{Media_Next}") ; Hold: Media Forward
                }
            }
        }

        if InputProcessor.IsReleased(XInput.RIGHT_THUMB) {
            if (!this.RsHandledAsHold && this.RsDownTick > 0) {
                ; Released before 350ms -> Tap: Enter
                SendInput("{Enter}")
            }
            this.RsDownTick := 0
            this.RsHandledAsHold := false
        }
    }

    static ProcessTriggers() {
        now := A_TickCount
        isStartHeld := (this.StartDownTick > 0 || InputProcessor.IsHeld(XInput.START))

        if (isStartHeld) {
            ; --- Start + Triggers: Windows Magnifier Zoom In / Zoom Out ---
            ; Right Trigger: Zoom In (Win + +)
            if (InputProcessor.RightTriggerPressed) {
                this.StartChordTriggered := true
                SendInput("#{NumpadAdd}")
                this.RtHoldTick := now
                this.NextRtRepeatTick := now + 320
            } else if (InputProcessor.RightTrigger >= ConfigManager.TriggerThreshold) {
                if (this.RtHoldTick == 0) {
                    this.StartChordTriggered := true
                    SendInput("#{NumpadAdd}")
                    this.RtHoldTick := now
                    this.NextRtRepeatTick := now + 320
                } else if (now >= this.NextRtRepeatTick) {
                    this.StartChordTriggered := true
                    SendInput("#{NumpadAdd}")
                    this.NextRtRepeatTick := now + 180
                }
            } else {
                this.RtHoldTick := 0
            }

            ; Left Trigger: Zoom Out (Win + -)
            if (InputProcessor.LeftTriggerPressed) {
                this.StartChordTriggered := true
                SendInput("#{NumpadSub}")
                this.LtHoldTick := now
                this.NextLtRepeatTick := now + 320
            } else if (InputProcessor.LeftTrigger >= ConfigManager.TriggerThreshold) {
                if (this.LtHoldTick == 0) {
                    this.StartChordTriggered := true
                    SendInput("#{NumpadSub}")
                    this.LtHoldTick := now
                    this.NextLtRepeatTick := now + 320
                } else if (now >= this.NextLtRepeatTick) {
                    this.StartChordTriggered := true
                    SendInput("#{NumpadSub}")
                    this.NextLtRepeatTick := now + 180
                }
            } else {
                this.LtHoldTick := 0
            }

            return
        }

        ; Determine if sticks are actively moving outside deadzone
        isRightStickMoving := (InputProcessor.RightStickX != 0.0 || InputProcessor.RightStickY != 0.0)
        isLeftStickMoving := (InputProcessor.LeftStickX != 0.0 || InputProcessor.LeftStickY != 0.0)

        ; --- Left Trigger: Progressive Volume Down (ONLY when left stick is NOT scrolling) ---
        if (isLeftStickMoving) {
            ; LT is speed control for scrolling -> do NOT trigger volume control
            this.LtHoldTick := 0
        } else {
            ; Stick is stationary: LT performs progressive volume control
            if (InputProcessor.LeftTriggerPressed) {
                SendInput("{Volume_Down}")
                this.LtHoldTick := now
                this.NextLtRepeatTick := now + 300 ; 300ms initial repeat delay
            } else if (InputProcessor.LeftTrigger >= ConfigManager.TriggerThreshold) {
                if (this.LtHoldTick == 0) {
                    this.LtHoldTick := now
                    this.NextLtRepeatTick := now + 300
                } else if (now >= this.NextLtRepeatTick) {
                    heldTime := now - this.LtHoldTick
                    ; Progressive Volume Ramping:
                    ; - First 800ms: 1 step per 120ms (gentle precision)
                    ; - 800ms to 1800ms: 1 step per 70ms (medium speed)
                    ; - Past 1800ms: 2 steps per 50ms (rapid sweep)
                    if (heldTime < 800) {
                        SendInput("{Volume_Down}")
                        this.NextLtRepeatTick := now + 120
                    } else if (heldTime < 1800) {
                        SendInput("{Volume_Down}")
                        this.NextLtRepeatTick := now + 70
                    } else {
                        SendInput("{Volume_Down 2}")
                        this.NextLtRepeatTick := now + 50
                    }
                }
            } else {
                this.LtHoldTick := 0
            }
        }

        ; --- Right Trigger: Progressive Volume Up (ONLY when right stick is NOT moving mouse cursor) ---
        if (isRightStickMoving) {
            ; RT is speed control for cursor -> do NOT trigger volume control
            this.RtHoldTick := 0
        } else {
            ; Stick is stationary: RT performs progressive volume control
            if (InputProcessor.RightTriggerPressed) {
                SendInput("{Volume_Up}")
                this.RtHoldTick := now
                this.NextRtRepeatTick := now + 300
            } else if (InputProcessor.RightTrigger >= ConfigManager.TriggerThreshold) {
                if (this.RtHoldTick == 0) {
                    this.RtHoldTick := now
                    this.NextRtRepeatTick := now + 300
                } else if (now >= this.NextRtRepeatTick) {
                    heldTime := now - this.RtHoldTick
                    if (heldTime < 800) {
                        SendInput("{Volume_Up}")
                        this.NextRtRepeatTick := now + 120
                    } else if (heldTime < 1800) {
                        SendInput("{Volume_Up}")
                        this.NextRtRepeatTick := now + 70
                    } else {
                        SendInput("{Volume_Up 2}")
                        this.NextRtRepeatTick := now + 50
                    }
                }
            } else {
                this.RtHoldTick := 0
            }
        }
    }

    static ProcessDpad() {
        isStartHeld := (this.StartDownTick > 0 || InputProcessor.IsHeld(XInput.START))

        if (isStartHeld) {
            ; --- Start + D-Pad: Windows Window Snapping ---
            if InputProcessor.IsPressed(XInput.DPAD_UP) {
                this.StartChordTriggered := true
                SendInput("#{Up}") ; Maximize active window
            }
            if InputProcessor.IsPressed(XInput.DPAD_DOWN) {
                this.StartChordTriggered := true
                SendInput("#{Down}") ; Restore / Minimize active window
            }
            if InputProcessor.IsPressed(XInput.DPAD_LEFT) {
                this.StartChordTriggered := true
                SendInput("#{Left}") ; Snap window to Left half
            }
            if InputProcessor.IsPressed(XInput.DPAD_RIGHT) {
                this.StartChordTriggered := true
                SendInput("#{Right}") ; Snap window to Right half
            }
        } else {
            ; Check D-Pad Mode: "Media" (sends synthetic arrow keys) vs "Navigation" (suppresses synthetic arrow keys)
            if (StateManager.DpadMode == "Media") {
                ; --- Media Mode: Send Arrow Keys for YouTube, Media Players, etc. ---
                if InputProcessor.IsPressed(XInput.DPAD_UP) {
                    SendInput("{Blind}{Up}")
                }
                if InputProcessor.IsPressed(XInput.DPAD_DOWN) {
                    SendInput("{Blind}{Down}")
                }
                if InputProcessor.IsPressed(XInput.DPAD_LEFT) {
                    SendInput("{Blind}{Left}")
                }
                if InputProcessor.IsPressed(XInput.DPAD_RIGHT) {
                    SendInput("{Blind}{Right}")
                }
            }
            ; Navigation Mode: Synthetic arrows are suppressed completely to avoid double-stepping in Explorer/Windows!
        }
    }


    ; Toggles the native Windows Touch Keyboard (TabTip.exe via ITipInvocation)
    static ToggleTouchKeyboard() {
        try {
            ; CLSID_UIHostNoLaunch and IID_ITipInvocation
            pTip := ComObject("{4CE576FA-83DC-4F88-951C-9D0782B4E376}", "{37C994E7-432B-4834-A2F7-DCE1F13B834B}")
            ; Call ITipInvocation::Toggle(HWND)
            ComCall(3, pTip, "Ptr", DllCall("user32\GetDesktopWindow", "Ptr"))
        } catch {
            ; Fallback: launch TabTip if COM invocation fails
            try Run('"C:\Program Files\Common Files\microsoft shared\ink\TabTip.exe"')
        }
    }

    static EmergencyReleaseAll() {
        try {
            ; Release Alt if Alt-Tab switcher was active
            if (this.AltTabActive) {
                DllCall("user32\keybd_event", "UChar", 0x12, "UChar", 0, "UInt", 2, "Ptr", 0)
                SendInput("{Alt up}")
                this.AltTabActive := false
            }

            ; Mouse buttons
            SendInput("{LButton up}")
            SendInput("{RButton up}")
            SendInput("{MButton up}")

            ; Modifiers
            SendInput("{Shift up}")
            SendInput("{Ctrl up}")
            SendInput("{Alt up}")
            SendInput("{LWin up}")

            if (this.XSinglePressTimer != 0) {
                SetTimer(this.XSinglePressTimer, 0)
            }
            this.XTapCount := 0

            if (this.YSinglePressTimer != 0) {
                SetTimer(this.YSinglePressTimer, 0)
            }
            this.YTapCount := 0
        }
        this.Reset()
    }

    static Reset() {
        this.MouseAccumX := 0.0
        this.MouseAccumY := 0.0
        this.FilteredX := 0.0
        this.FilteredY := 0.0
        this.ScrollAccumX := 0.0
        this.ScrollAccumY := 0.0
        this.ScrollHoldStartTick := 0
        this.LbDownTick := 0
        this.LbHandledAsHold := false
        this.BDownTick := 0
        this.BHoldDetected := false
        this.AltTabActive := false
        this.ADownTick := 0
        this.AHandledAsHold := false
        this.YDownTick := 0
        this.YHandledAsHold := false
        if (this.YSinglePressTimer != 0) {
            SetTimer(this.YSinglePressTimer, 0)
        }
        this.YTapCount := 0
        this.XDownTick := 0
        this.XHandledAsHold := false
        this.XTapCount := 0
        this.BackDownTick := 0
        this.BackChordTriggered := false
        this.BackStickLatched := false
        this.StartDownTick := 0
        this.StartChordTriggered := false
        this.DesktopSwitchLatched := false
        this.LsDownTick := 0
        this.LsHandledAsHold := false
        this.RsDownTick := 0
        this.RsHandledAsHold := false
        this.LtHoldTick := 0
        this.RtHoldTick := 0
    }
}
