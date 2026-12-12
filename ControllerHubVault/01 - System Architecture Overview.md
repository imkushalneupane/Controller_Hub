---
title: 01 - System Architecture Overview
tags:
  - architecture
  - overview
---

Up: [[00 - Controller Hub Home]]

# System Architecture Overview

**Controller Hub** transforms an XInput gamepad into a couch-ergonomic Windows desktop mouse, keyboard chord deck, window manager, media remote, and radial app launcher—while stepping completely out of the way (`Idle` / `AbsoluteIdle`) when gaming or when no controller is connected.

![[Diagrams/01 - High Level System Architecture.excalidraw]]

---

## Architectural Constraints & Principles

1. **Pure Win32 + AutoHotkey v2**: Zero third-party drivers (no ViGEm, no HidHide) and zero external runtimes. Uses `xinput1_4.dll` (fallback `xinput1_3.dll`), `user32.dll`, `kernel32.dll`, `psapi.dll`, `winmm.dll`, `dwmapi.dll`, and `gdiplus.dll`.
2. **Event-Driven Core + Adaptive Polling**:
   - USB/Bluetooth arrival/removal: `WM_DEVICECHANGE` (`RegisterDeviceNotification`).
   - Charger plug/unplug & sleep resume: `WM_POWERBROADCAST` (`RegisterPowerSettingNotification`).
   - Controller state reads: packet-aware `SetTimer` managed by [[03 - Hardware & Polling Engine|PollingManager]].
3. **Orthogonal State Model**: Operating Mode (`AbsoluteIdle`, `Idle`, `Desktop`) and Power Profile (`AC`, `Battery`) operate independently inside [[02 - Lifecycle & State Machine|StateManager]].
4. **Fail-Safe Neutralization**: Leaving `Desktop` mode, disconnecting hardware, or exiting `Main.ahk` immediately releases synthetic mouse buttons and modifiers.

---

## Layered Module Map

```text
Z:\Projects\Controller Hub\
├── Main.ahk                     # Entry point, init order, ControllerPollLoop, global hotkeys, CleanShutdown
├── Config/
│   ├── ConfigManager.ahk        # INI reader/writer (Settings.ini)
│   └── Settings.ini             # Persisted deadzone, sensitivity, polling, timeouts, radial slots
├── Core/
│   ├── StateManager.ahk         # Single Source of Truth + observer listener registry
│   ├── ModeManager.ahk          # Mode transitions, haptic triggers, synthetic input release
│   ├── PowerManager.ahk         # WM_POWERBROADCAST, Win11 EcoQoS E-core pinning, EmptyWorkingSet
│   ├── PollingManager.ahk       # Adaptive timer intervals, 1000ms decay, timeBeginPeriod(1)
│   └── InactivityManager.ahk    # Dual OS + controller inactivity monitor -> auto-Idle
├── Input/
│   ├── XInput.ahk               # DllCall wrapper for XInputGetStateEx (Ordinal 100) & XInputSetState
│   ├── ControllerManager.ahk    # Slot discovery (0-3), WM_DEVICECHANGE, Poll vs PollGuideOnly
│   ├── InputProcessor.ahk       # Bitmask edges, trigger thresholds, radial deadzone normalization
│   ├── GuideButton.ahk          # Non-blocking Tap / Double-Tap / 750ms Hold state machine
│   └── InputMapper.ahk          # Cursor EMA, scroll, chords, Magnifier zoom, Touch Keyboard COM
├── GUI/
│   ├── GdipHelper.ahk           # GDI+ lifecycle, DIB sections, UpdateLayeredWindow alpha
│   ├── RadialMenu.ahk           # 4-wedge donut HUD launcher (LB Hold / Ctrl+Alt+R)
│   ├── SettingsWindow.ahk       # 5-tab settings GUI + live 10 Hz 2D Analog Stick Radar
│   ├── Notifications.ahk        # Translucent non-focus-stealing toast (WS_EX_NOACTIVATE)
│   └── TrayManager.ahk          # Dynamic system tray menu & live tooltip
└── Assets/                      # Preloaded PNG icons for Radial Menu (spotify, zen, explorer, stremio)
```

---

## Startup Initialization Order (`Main.ahk`)

1. `ConfigManager.Init()` — Loads `Config/Settings.ini` into typed runtime defaults.
2. `StateManager.Init()` — Sets initial state (`Idle`, `DpadMode = "Media"`) and queries `GetSystemPowerStatus` for initial `AC` vs. `Battery` profile.
3. Creates hidden message-only window `g_MsgGui` (`g_MsgHwnd`) to receive Windows hardware & power broadcasts.
4. Initializes Hardware & Input (`XInput`, `HapticManager`, `ControllerManager`, `GuideButton`, `InputMapper`).
5. Initializes GUI (`Notifications`, `RadialMenu`, `SettingsWindow`, `TrayManager`).
6. Initializes OS Monitors (`PowerManager`, `InactivityManager`) and registers `OnAppStateNotification`.
7. Starts `PollingManager`: enters `Idle` if a controller slot `0–3` responds, otherwise enters `AbsoluteIdle` (zero active polling).

---

## Related Notes

- Next: [[02 - Lifecycle & State Machine]]
- Deep Dive: [[03 - Hardware & Polling Engine]]
- Input Math & Chords: [[04 - Input Processing & Desktop Mapping]]
- Visual Layer: [[06 - GUI, GDI+ HUD & Config]]
