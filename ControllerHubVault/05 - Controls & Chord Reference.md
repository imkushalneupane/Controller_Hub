---
title: 05 - Controls & Chord Reference
tags:
  - reference
  - controls
  - shortcuts
---

Up: [[00 - Controller Hub Home]] | Prev: [[04 - Input Processing & Desktop Mapping]] | Next: [[06 - GUI, GDI+ HUD & Config]]

# Controls & Chord Reference

All mappings below apply in **Desktop Mode** (except **Guide**, which operates in both `Idle` and `Desktop` modes).

---

## Global Guide Button (`GuideButton.ahk`)

| Action | Trigger | Behavior |
| :--- | :--- | :--- |
| **Tap** | Quick press ($< 750\text{ ms}$, single) | Toggle `Idle` <-> `Desktop` Mode |
| **Double Tap** | Two taps within `240 ms` | Lock PC (`user32\LockWorkStation`) + full haptic buzz |
| **Hold** | Hold $\ge 750\text{ ms}$ | Haptic pulse + toggle **Settings & Diagnostics** GUI |

---

## Sticks, Bumpers & Triggers (`InputMapper.ahk`)

| Input | Tap / Normal Action | Hold / Secondary Action |
| :--- | :--- | :--- |
| **Right Stick (RS)** | Move Mouse Cursor ($mag^{1.35}$ + Adaptive EMA) | Frozen when `Back` held or Alt-Tab active |
| **Left Stick (LS)** | Vertical & Horizontal Scroll (progressive `1.0x–2.5x`) | Frozen when `Start` held or Alt-Tab active |
| **LS Click** | `Esc` (instant on release $< 350\text{ ms}$) | Hold $\ge 350\text{ ms}$: `Media_Prev` |
| **RS Click** | `Enter` (instant on release $< 350\text{ ms}$) | Hold $\ge 350\text{ ms}$: `Media_Next` |
| **Right Bumper (RB)** | Left Mouse Button (`LButton down/up`) | Hold for click-and-drag |
| **Left Bumper (LB)** | Tap ($< 350\text{ ms}$): Right Mouse Click (`RButton`) | Hold $\ge 350\text{ ms}$: Open **Radial Menu HUD** |
| **Right Trigger (RT)** | Moving RS: `1.0x–3.0x` Cursor Turbo | Stationary RS: Progressive `Volume_Up` |
| **Left Trigger (LT)** | Moving LS: `1.0x–3.0x` Scroll Turbo | Stationary LS: Progressive `Volume_Down` |

---

## Face Buttons (`InputMapper.ahk`)

| Button | Single Tap | Double Tap (`220 ms` window) | Hold ($\ge 350\text{ ms}$ / `400 ms` B) |
| :--- | :--- | :--- | :--- |
| **A** | `Media_Play_Pause` (or commit Alt-Tab if active) | — | Toggle Windows Touch Keyboard (`ITipInvocation`) |
| **B** | Toggle Alt-Tab Switcher (`Alt down` + `Tab`) | — | Show Desktop (`Win + D`, closes Alt-Tab first) |
| **X** | `Volume_Mute` | Close Tab / Window (`Ctrl + W`) | Close Application (`Alt + F4`) |
| **Y** | `f` (Video player fullscreen / search) | Toggle D-Pad Mode (`Media` <-> `Navigation`, Desktop only) | Browser Fullscreen (`F11`) |

---

## `Back` Hold Chord Layer (`Back` Tap = `XButton1` Browser Back)

| Chord | Category | Output |
| :--- | :--- | :--- |
| **Back + A** | Clipboard | Copy (`Ctrl + C`) |
| **Back + X** | Clipboard | Cut (`Ctrl + X`) |
| **Back + Y** | Clipboard | Paste (`Ctrl + V`) |
| **Back + B** | Edit | Delete (`{Del}`) |
| **Back + RS Up** | Windows Shell | Action Center / Quick Settings (`Win + A`) |
| **Back + RS Right** | Windows Audio | Sound Output Device Switcher (`Ctrl + Win + V`) |
| **Back + RS Down** | App / Quick | `Alt + A` |
| **Back + RS Left** | Browser | New Tab (`Ctrl + T`) |

---

## `Start` Hold Chord Layer (`Start` Tap = `XButton2` Browser Forward)

| Chord | Category | Output |
| :--- | :--- | :--- |
| **Start + D-Pad Up** | Window Snap | Maximize (`Win + Up`) |
| **Start + D-Pad Down** | Window Snap | Restore / Minimize (`Win + Down`) |
| **Start + D-Pad Left** | Window Snap | Snap Left (`Win + Left`) |
| **Start + D-Pad Right** | Window Snap | Snap Right (`Win + Right`) |
| **Start + LS Left / Right** | Virtual Desktop | Switch Desktop Left / Right (`Ctrl + Win + Left/Right`) |
| **Start + LS Click** | Multi-Monitor | Move Window to Next Monitor (`Win + Shift + Right`) |
| **Start + RT** | Magnifier | Zoom In (`Win + Numpad+`) |
| **Start + LT** | Magnifier | Zoom Out (`Win + Numpad-`) |
| **Start + LB** | Magnifier | Close Magnifier (`Win + Esc`) |

---

## D-Pad Standalone (`Media` vs. `Navigation`)

- **Media Mode *(Default)***: Sends `{Blind}{Up}`, `{Blind}{Down}`, `{Blind}{Left}`, `{Blind}{Right}` (ideal for YouTube/media seeking).
- **Navigation Mode**: Suppresses synthetic arrow keys so native Windows / File Explorer controller navigation moves cleanly `1` item at a time.

---

## Keyboard Dev/Test Hotkeys (`Main.ahk`)

| Hotkey           | Action                                            |
| :--------------- | :------------------------------------------------ |
| `Ctrl + Alt + B` | Force **Battery** Power Profile (manual override) |
| `Ctrl + Alt + P` | Restore **Automatic** Power Detection             |
| `Ctrl + Alt + R` | Toggle **Radial Menu HUD**                        |
