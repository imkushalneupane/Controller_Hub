---
title: 03 - Hardware & Polling Engine
tags:
  - architecture
  - xinput
  - power
  - performance
---

Up: [[00 - Controller Hub Home]] | Prev: [[02 - Lifecycle & State Machine]] | Next: [[04 - Input Processing & Desktop Mapping]]

# Hardware & Polling Engine

This layer bridges raw Windows XInput hardware, power notifications, and adaptive timer scheduling so Desktop mode feels like 100 Hz native hardware while Idle/Disconnected states draw near-zero battery and CPU.

---

## 1. Undocumented Guide Button Access (`Input/XInput.ahk`)

Standard `XInputGetState` masks out the Xbox Guide button. `XInput.ahk` dynamically loads `xinput1_4.dll` (fallback `xinput1_3.dll`) and resolves **Export Ordinal 100** (`XInputGetStateEx`):
- Expose bit **`0x0400`** (`XInput.GUIDE`) alongside standard `DPAD`, `START`, `BACK`, `THUMB`, `SHOULDER`, and `A/B/X/Y` flags.
- Exposes `XInputSetState` for dual-motor rumble control (`0–65535`).
- Freed cleanly on shutdown via `FreeLibrary`.

---

## 2. Device Discovery & Packet Caching (`Input/ControllerManager.ahk`)

### Event-Driven Plug / Unplug (`WM_DEVICECHANGE`)
- Registers `DEVICE_NOTIFY_ALL_INTERFACE_CLASSES` on `g_MsgHwnd` during initialization.
- **`DBT_DEVICEARRIVAL (0x8000)`**: Schedules `OnDeviceAttachedEvent()` (`-250 ms` delay for XInput driver binding). Scans slots `0–3`; if found, wakes from `AbsoluteIdle` into `Idle`.
- **`DBT_DEVICEREMOVECOMPLETE (0x8004)`**: Schedules `OnDeviceDetachedEvent()` (`-100 ms`). If `ActiveSlot` fails `XInput.GetState()`, calls `HandleDisconnection()`, resets `InputProcessor`, and transitions to `AbsoluteIdle`.
- Includes a slow `3000 ms` fallback reconnection scan inside `Poll()` if a poll fails while active.

### Zero-Work Packet Deduplication
Every XInput `XINPUT_STATE` buffer (16 bytes) begins with `dwPacketNumber` (offset `0`, `UInt`):
- If `packet == InputProcessor.PacketNumber`, nothing on the controller changed -> `Poll()` clears single-frame edge masks (`PressedButtons`, `ReleasedButtons`, trigger press/release flags) and returns `0`, skipping all deadzone `Sqrt()` math.
- In `Idle` mode, `PollGuideOnly()` bypasses `InputProcessor` completely and reads only `wButtons` (`NumGet(StateBuffer, 4, "UShort") & 0x0400`).

---

## 3. Adaptive Polling & Timer Resolution (`Core/PollingManager.ahk`)

| State | Active Interval | Relaxed Interval | OS Timer Resolution (`winmm`) |
| :--- | :---: | :---: | :--- |
| `AbsoluteIdle` (Disconnected) | Timer Stopped (`0`) | — | Standard (`15.6 ms`) |
| `Idle` (Standby / Gaming) | `100 ms` (boosts to `10–20 ms` during Guide press/window) | — | Standard (`15.6 ms`) |
| `Desktop` + `Battery` | `30 ms` | `100 ms` (after `1000 ms` no input) | Standard (`15.6 ms`) |
| `Desktop` + `AC` | **`10 ms` (100 Hz)** | `100 ms` (after `1000 ms` no input) | **`1 ms`** (`timeBeginPeriod(1)`) when active |

`CheckAdaptiveDecay(hasActiveInput)` pauses decay whenever `GuideButton.PressCount > 0` or `InputMapper.AltTabActive` is open, and snaps immediately out of `IsRelaxed` on the very first active packet.

---

## 4. OS Power, EcoQoS & RAM Trimming (`Core/PowerManager.ahk`)

- **Real-Time AC/Battery Switching**: Listens to `WM_POWERBROADCAST (0x0218)` for `GUID_ACDC_POWER_SOURCE` (`PBT_POWERSETTINGCHANGE`) plus sleep-resume events (`PBT_APMRESUMEAUTOMATIC`, `PBT_APMRESUMESUSPEND`, `PBT_APMPOWERSTATUSCHANGE`). Respects `StateManager.IsManualPowerOverride` (`Ctrl+Alt+B` / `Ctrl+Alt+P` / Tray).
- **Windows 11 EcoQoS (`SetProcessInformation` Class 4)**:
  - Active (`1`) when in `Idle`, `AbsoluteIdle`, or `Battery` -> pins the process to Efficiency cores (E-cores).
  - Disabled (`0`) **only** in active `Desktop + AC` mode for responsive cursor tracking.
- **Process Scheduling (`SetPriorityClass`)**: `BELOW_NORMAL_PRIORITY_CLASS (0x4000)` in `Idle`/`AbsoluteIdle` so games keep full CPU priority; `NORMAL_PRIORITY_CLASS (0x0020)` in `Desktop`.
- **Memory Working-Set Trimming (`psapi\EmptyWorkingSet`)**: Purges non-essential pages upon entering `Idle`/`AbsoluteIdle` and after closing/saving Settings, dropping physical RAM usage to **~3.5–5 MB**.

---

## 5. Dual-Source Inactivity Monitor (`Core/InactivityManager.ahk`)

- Runs a `10000 ms` timer **strictly while `CurrentMode == "Desktop"`** (completely stopped in `Idle` / `AbsoluteIdle`).
- Computes `elapsedMs := Min(osElapsedMs, controllerElapsedMs)` from both Win32 `GetLastInputInfo` (keyboard/mouse) and `StateManager.LastControllerInputTime` (controller packets).
- Auto-transitions to `Idle` after `30 min` (`AC`) or `5 min` (`Battery`).
