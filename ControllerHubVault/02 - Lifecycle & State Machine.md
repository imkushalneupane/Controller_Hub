---
title: 02 - Lifecycle & State Machine
tags:
  - architecture
  - state-machine
  - lifecycle
---

Up: [[00 - Controller Hub Home]] | Prev: [[01 - System Architecture Overview]] | Next: [[03 - Hardware & Polling Engine]]

# Lifecycle & State Machine

Controller Hub separates **what the controller does** (Operating Mode) from **how aggressively the engine runs** (Power Profile) and **how the D-Pad behaves** (`Media` vs. `Navigation`).

![[Diagrams/02 - State Machine & Power Lifecycle.excalidraw|692]]

---

## Single Source of Truth (`Core/StateManager.ahk`)

All state lives in `StateManager` static properties and broadcasts changes synchronously to registered observers via `StateManager.Notify(eventType, arg1, arg2)`:

| Property | Values | Purpose |
| :--- | :--- | :--- |
| `CurrentMode` | `"AbsoluteIdle"`, `"Idle"`, `"Desktop"` | Controls polling loop depth and input emulation |
| `CurrentPowerProfile` | `"AC"`, `"Battery"` | Controls poll intervals, mouse speed, EcoQoS, inactivity timeout |
| `IsManualPowerOverride` | `true` / `false` | Locks user-chosen power profile against `WM_POWERBROADCAST` |
| `IsControllerConnected` | `true` / `false` | Updated by `ControllerManager` slot probes & device events |
| `IsRadialMenuOpen` | `true` / `false` | Routes polling input exclusively to `RadialMenu.ProcessInput()` |
| `IsSettingsOpen` | `true` / `false` | Opens/hides `SettingsWindow` and its 10 Hz live radar timer |
| `DpadMode` | `"Media"`, `"Navigation"` | Toggles synthetic D-Pad arrow keys in Desktop Mode |
| `LastControllerInputTime` | Tick timestamp (`A_TickCount`) | Prevents `InactivityManager` from sleeping during active gamepad use |

### Observer Events Emitted

- `"ModeChanged"` `(newMode, oldMode)`
- `"PowerChanged"` `(newProfile, isManual)`
- `"ControllerChanged"` `(isConnected)`
- `"RadialChanged"` `(isOpen)`
- `"SettingsChanged"` `(isOpen)`
- `"DpadModeChanged"` `(newDpadMode)`

Subsystems subscribing to these events: `PollingManager`, `PowerManager`, `InactivityManager`, `RadialMenu`, `SettingsWindow`, `TrayManager`, and `OnAppStateNotification` in `Main.ahk`.

---

## Operating Modes

### 1. `AbsoluteIdle` (Controller Disconnected)
- **Polling Timer**: Completely **stopped** (`CurrentInterval = 0`, 0% CPU).
- **High-Res OS Timer**: Released (`timeEndPeriod(1)`).
- **CPU / RAM Policy**: Windows 11 **EcoQoS enabled** (E-cores), `BELOW_NORMAL_PRIORITY_CLASS`, and `psapi\EmptyWorkingSet` sweeps physical RAM down to **~3.5–5 MB**.
- **Wakeup**: Event-driven via `WM_DEVICECHANGE` (`DBT_DEVICEARRIVAL`) -> `ControllerManager.OnDeviceAttachedEvent()` -> transitions to `Idle`.

### 2. `Idle` (Pass-Through / Gaming Standby)
- **Input Emulation**: Completely disabled; native games receive unmodified XInput packets.
- **Polling Loop**: Calls `ControllerManager.PollGuideOnly()` every `100 ms` (`ConfigManager.IdleMs`) — reads only the `wButtons` bitmask (`0x0400` Guide bit) and skips all stick trigonometry and normalization.
- **CPU / RAM Policy**: EcoQoS active, `Below Normal` priority, physical RAM trimmed on entry.
- **Transitions**:
  - **Guide Tap** -> `Desktop` Mode.
  - **Guide Double-Tap** -> Lock Workstation (`LockWorkStation`).
  - **Guide Hold (750 ms)** -> Toggle Settings GUI.
  - **Hardware Unplug** -> `AbsoluteIdle`.

### 3. `Desktop` (Full Couch Navigation)
- **Input Emulation**: Full mouse cursor, scroll, chords, volume, Radial Menu, and Magnifier active via [[04 - Input Processing & Desktop Mapping|InputMapper]].
- **Polling Loop**: Runs `ControllerManager.Poll()` at **10 ms (AC)** or **30 ms (Battery)** while active; decays to **100 ms** (`RelaxedDesktopMs`) after `1000 ms` of stationary input, then wakes immediately on the next packet change.
- **High-Res Timer & Scheduling**: Enables `timeBeginPeriod(1)` and P-core Normal scheduling (`0x20`) **only** during active AC Desktop polling.
- **D-Pad Sub-Modes** (Desktop Mode only, toggled via **Double-Tap Y** or Tray Menu):
  - `Media` *(Default)*: Sends synthetic `{Up/Down/Left/Right}` keys for YouTube/players.
  - `Navigation`: Suppresses synthetic D-Pad arrows so native Windows/File Explorer navigation doesn't double-step.
- **Transitions**:
  - **Guide Tap** -> `Idle` Mode.
  - **Inactivity Timeout** (AC: 30 min, Battery: 5 min) -> `Idle` Mode.

---

## Mode Transition Safety (`ModeManager.ahk`)

Whenever leaving `Desktop` mode (`oldMode == "Desktop"`), `ModeManager.ReleaseSyntheticInputs()` runs **before** updating `StateManager`:
- Calls `InputMapper.EmergencyReleaseAll()` (clears `AltTabActive`, cancels `XSinglePressTimer`/`YSinglePressTimer`, releases mouse buttons & modifiers, resets accumulators).
- Double-checks `GetKeyState(...)` for `LButton`, `RButton`, `MButton`, `Shift`, `Ctrl`, `Alt`, `LWin` and sends explicit `up` events.
- Plays mode-specific haptic feedback via [[06 - GUI, GDI+ HUD & Config|HapticManager]] and reschedules [[03 - Hardware & Polling Engine|PollingManager]].
