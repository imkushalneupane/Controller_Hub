#Requires AutoHotkey v2.0
#SingleInstance Force
Persistent(true)

; ==============================================================================
; CONTROLLER HUB - Master Automation & Navigation Engine
; Platform: Windows 10 / Windows 11
; Runtime: AutoHotkey v2 Native
; ==============================================================================

; --- Module Includes ---
#Include "Config\ConfigManager.ahk"
#Include "Core\StateManager.ahk"
#Include "Core\PollingManager.ahk"
#Include "Core\ModeManager.ahk"
#Include "Core\PowerManager.ahk"
#Include "Core\InactivityManager.ahk"
#Include "Core\HapticManager.ahk"
#Include "Input\XInput.ahk"
#Include "Input\InputProcessor.ahk"
#Include "Input\ControllerManager.ahk"
#Include "Input\GuideButton.ahk"
#Include "Input\InputMapper.ahk"
#Include "GUI\Notifications.ahk"
#Include "GUI\RadialMenu.ahk"
#Include "GUI\SettingsWindow.ahk"
#Include "GUI\TrayManager.ahk"

; --- Global State Variables ---
global g_MsgGui := ""
global g_MsgHwnd := 0

; Register Clean Shutdown Callback
OnExit(CleanShutdown)

; Initialize Subsystems
InitApplication()

; ------------------------------------------------------------------------------
; Application Subsystem Initialization
; ------------------------------------------------------------------------------
InitApplication() {
    global g_MsgGui, g_MsgHwnd

    ; 1. Configuration & Games Allowlist
    ConfigManager.Init()

    ; 2. Central State Container (Single Source of Truth)
    StateManager.Init()

    ; 3. Hidden Message Window for OS Broadcasts
    g_MsgGui := Gui("-Caption +ToolWindow")
    g_MsgHwnd := g_MsgGui.Hwnd

    ; 4. Hardware & Input Engine
    XInput.Init()
    HapticManager.Init()
    ControllerManager.Init(g_MsgHwnd)
    GuideButton.Init()
    InputMapper.Init()

    ; 5. GUI Modules
    Notifications.Init()
    RadialMenu.Init()
    SettingsWindow.Init()
    TrayManager.Init()

    ; 6. OS Integration & Event Monitors
    PowerManager.Init(g_MsgHwnd)
    InactivityManager.Init()

    ; 7. Subscribe Notification Listener
    StateManager.RegisterListener(OnAppStateNotification)

    ; 8. Adaptive Polling Engine
    PollingManager.Init(ControllerPollLoop)
    if (StateManager.IsControllerConnected) {
        StateManager.SetMode("Idle")
    } else {
        StateManager.SetMode("AbsoluteIdle")
    }
    PollingManager.Start()

    ; Startup Toast
    Notifications.Show("Controller Hub Initialized (" . StateManager.CurrentMode . " Mode)")
}

; ------------------------------------------------------------------------------
; Master Controller Polling Loop
; Triggered by PollingManager at adaptive intervals
; ------------------------------------------------------------------------------
ControllerPollLoop() {
    ; In Idle Mode: strictly check Guide button via lean single-register read.
    ; Skips all deadzone math, stick calculations, trigger thresholds, and adaptive decay.
    if (StateManager.CurrentMode == "Idle") {
        guideState := ControllerManager.PollGuideOnly()
        if (guideState != -1) {
            GuideButton.Process(guideState == 1)
        }
        return
    }

    ; Desktop Mode: Query controller state with active thresholds
    pollResult := ControllerManager.Poll(ConfigManager.Deadzone, ConfigManager.TriggerThreshold)

    ; If disconnected, pollResult is -1
    if (pollResult == -1) {
        PollingManager.CheckAdaptiveDecay(false)
        return
    }

    ; Process Guide Button (Tap = Mode Toggle | Double = Lock PC | Hold = Settings GUI)
    isGuideDown := (InputProcessor.CurrentButtons & XInput.GUIDE) != 0
    GuideButton.Process(isGuideDown)

    ; Process inputs if new packet or active inputs currently held
    if (pollResult == 1 || InputProcessor.HasActiveInput) {
        ; 1. Radial Menu Navigation (If currently summoned)
        if (StateManager.IsRadialMenuOpen) {
            RadialMenu.ProcessInput()
        }
        ; 2. Desktop Mode Input Mapping
        else if (StateManager.CurrentMode == "Desktop") {
            InputMapper.ProcessDesktopInput()
        }
    }

    ; Smart Adaptive Decay: throttle frequency if sticks are centered & no buttons held (Desktop Mode only)
    PollingManager.CheckAdaptiveDecay(InputProcessor.HasActiveInput)
}

; ------------------------------------------------------------------------------
; State Change Notifications
; ------------------------------------------------------------------------------
OnAppStateNotification(eventType, arg1, arg2) {
    if (eventType == "ModeChanged") {
        ; Mode-specific accent color & badge
        color := (arg1 == "Desktop") ? "00FFCC" : "8E9AA8"
        Notifications.Show(arg1 . " Mode Activated", 2200, color, "MODE // " . StrUpper(arg1))
    }
    else if (eventType == "PowerChanged") {
        statusType := arg2 ? "Manual" : "Auto"
        ; Power-specific accent color & badge: AC = Cyber Blue (00B4D8), Battery = Warm Amber (FFAA00)
        color := (arg1 == "Battery") ? "FFAA00" : "00B4D8"
        Notifications.Show(arg1 . " Power Profile (" . statusType . ")", 2200, color, "POWER // " . StrUpper(arg1))
    }
    else if (eventType == "ControllerChanged") {
        if (arg1)
            Notifications.Show("Controller Connected (Slot " . ControllerManager.ActiveSlot . ")", 2200, "00FFCC", "HARDWARE // CONNECTED")
        else
            Notifications.Show("Controller Disconnected", 2200, "FF3366", "HARDWARE // DISCONNECTED")
    }
}

; ------------------------------------------------------------------------------
; Hotkeys (Manual Overrides & Testing Shortcuts)
; ------------------------------------------------------------------------------
; Ctrl + Alt + B: Force Battery Profile
^!b::
{
    PowerManager.ForceBattery()
}

; Ctrl + Alt + P: Restore Automatic Power Detection
^!p::
{
    PowerManager.RestoreAuto()
}

; Ctrl + Alt + R: Toggle Radial Menu (Keyboard Shortcut for Testing)
^!r::
{
    StateManager.SetRadialMenuOpen(!StateManager.IsRadialMenuOpen)
}

; ------------------------------------------------------------------------------
; Graceful Shutdown
; ------------------------------------------------------------------------------
CleanShutdown(ExitReason, ExitCode) {
    global g_MsgGui

    ; 1. Emergency release of synthetic inputs
    try InputMapper.EmergencyReleaseAll()

    ; 2. Stop Timers & Polling
    try PollingManager.Stop()
    try HapticManager.Cancel()

    ; 3. Unhook Power Broadcasts
    try PowerManager.UnregisterPowerNotification()

    ; 4. Free XInput Library
    try XInput.Free()

    ; 5. Destroy Hidden Window
    if (g_MsgGui != "") {
        try g_MsgGui.Destroy()
        g_MsgGui := ""
    }

    return 0
}
