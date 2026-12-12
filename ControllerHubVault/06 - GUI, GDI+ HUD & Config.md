---
title: 06 - GUI, GDI+ HUD & Config
tags:
  - architecture
  - gui
  - gdiplus
  - config
---

Up: [[00 - Controller Hub Home]] | Prev: [[05 - Controls & Chord Reference]]

# GUI, GDI+ HUD & Configuration

Controller Hub's interface layer uses native Windows GDI+ layered surfaces and dark-themed AHK v2 GUIs designed for **zero background overhead** when closed and **non-focus-stealing** overlays when summoned.

---

## 1. GDI+ Graphics Pipeline (`GUI/GdipHelper.ahk`)

Shared wrapper around `gdiplus.dll`, `gdi32.dll`, and `user32.dll`:
- Initializes GDI+ once (`GdiplusStartup`), configures `SmoothingModeAntiAlias (4)` and `TextRenderingHintAntiAlias (4)`.
- Creates 32-bit top-down ARGB DIB sections (`CreateDIBSection`) for flicker-free offscreen rendering.
- Supports `FillPie`, `DrawPie`, `FillEllipse`, `DrawEllipse`, `DrawLine`, `LoadBitmap`, `DrawImage`, `DrawString`, and per-pixel alpha compositing via `user32\UpdateLayeredWindow` (`ULW_ALPHA = 0x02`).

---

## 2. Radial Shortcut Menu HUD (`GUI/RadialMenu.ahk`)

- **Window Setup**: `+AlwaysOnTop +ToolWindow -Caption +E0x80000 (WS_EX_LAYERED) +E0x08000000 (WS_EX_NOACTIVATE)` — floats centered over any full-screen/desktop app without stealing keyboard focus.
- **Donut Geometry (`520 × 520`)**: 4 directional pie wedges (North, East, South, West) separated by `3°` gaps, with a `SourceCopy` transparent inner cutout and dark translucent center dial (`0xEB0B0E14`) displaying the highlighted app icon, uppercase title, category, and theme color.
- **Navigation**:
  - `ProcessInput()` reads Right Stick (fallback Left Stick) when $mag \ge 0.35$, converts vector to screen angle via `msvcrt\atan2(-ry, rx)`, and selects the closest directional wedge; also supports D-Pad cardinal selection.
  - **`A`** (or `Enter`): launches selected target (`Run(item.Path)`) and closes HUD.
  - **`B`** (or `Esc`): closes HUD without launching.
- **Dynamic Icons (`ResolveIcon`)**: Auto-matches configured labels/paths to `Assets\spotify.png`, `zen.png`, `explorer.png`, or `stremio.png`.

---

## 3. Settings & Live Diagnostics (`GUI/SettingsWindow.ahk`)

Toggled via **Guide Hold (750 ms)** or **System Tray**; opens centered (`680 × 560`) with Windows 11 dark title bar (`dwmapi\DwmSetWindowAttribute` attr `20`):

| Tab | Contents |
| :--- | :--- |
| **1. Mouse & Sticks** | Right Stick AC/Battery sensitivity, Invert Y-Axis, Analog Deadzone (`0.05–0.45`), Scroll Speed |
| **2. Power & Polling** | AC/Battery/Idle polling rates (`ms`), Inactivity timeouts (`min`), Power Profile override (`Auto / AC / Battery`) |
| **3. Buttons & Modes** | Active Mode toggle (`Idle / Desktop`), Trigger threshold, Hold/Multi-press timing, Quick Reference Card |
| **4. Radial Menu** | 4 slot editors (Label, Target Path, native `FileSelect` Browse dialog), hot-reloads `RadialMenu` bitmaps on Save |
| **5. Live Diagnostics** | Controller status, Mode, Power, EcoQoS, Polling rate, Timer res, Scheduling class, button hex mask, trigger values, and **2D Stick Radar** |

### 2D Stick Radar Visualizer (`RenderStickRadar`)
- Draws two live scopes (`LS` and `RS`) onto a `300 × 150` DIB bitmap pushed via `STM_SETIMAGE (0x0172)`.
- Renders outer `1.0` circle, crosshairs, amber deadzone radius ring (`ConfigManager.Deadzone`), direction vector, and glowing cyan position dot.
- **Zero Idle Cost**: Runs on a `100 ms` (`10 Hz`) timer **strictly while `SettingsWindow` is open**; `Hide()` kills the timer immediately (`SetTimer(this.StatusTimer, 0)`) and `OnClose()` trims RAM via `PowerManager.TrimWorkingSet()`.

---

## 4. Notifications, Haptics & System Tray

- **`GUI/Notifications.ahk`**: Layered bottom-right HUD toast (`350 × 66`, `WS_EX_NOACTIVATE`, rounded corners, `230/255` alpha) with a left Operating Mode bar (`Desktop = #00FFCC`, `Idle = #6B7280`) and right Power jewel (`AC = #00B4D8`, `Battery = #FFAA00`). Auto-dismisses after `1500–2400 ms`.
- **`Core/HapticManager.ahk`**: Non-blocking single-pulse (`PlaySinglePulse` / `Pulse`) and multi-step `PlaySequence()` rumble feedback for Mode switches, Workstation Lock, Settings toggle, and D-Pad Mode toggle (`Media` crisp double-tick vs. `Navigation` punchy rumble).
- **`GUI/TrayManager.ahk`**: Context menu for Mode switching, D-Pad Mode (`Media`/`Navigation`), Power overrides, Radial Menu, Lock PC, Settings, and Exit, with a live multi-line status tooltip.

---

## 5. Configuration Schema (`Config/ConfigManager.ahk` & `Settings.ini`)

| Section | Keys | Defaults |
| :--- | :--- | :--- |
| `[Controller]` | `Deadzone`, `TriggerThreshold`, `InvertVerticalMouse`, `MultiPressWindowMs`, `LBHoldThresholdMs` | `0.20`, `30`, `0`, `450`, `350` |
| `[Mouse]` | `AC_Sensitivity`, `Battery_Sensitivity`, `ScrollSpeed` | `14`, `10`, `1` |
| `[Polling]` | `AC_DesktopMs`, `Battery_DesktopMs`, `IdleMs`, `InactivityDecayMs`, `RelaxedDesktopMs` | `10`, `30`, `100`, `1000`, `100` |
| `[Inactivity]` | `AC_TimeoutMinutes`, `Battery_TimeoutMinutes` | `30`, `5` |
| `[RadialMenu]` | `Item1_Label..Item4_Label`, `Item1_Path..Item4_Path` | Spotify, File Explorer, Browser, Stremio |
