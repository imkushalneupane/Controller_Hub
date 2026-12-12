---
title: 04 - Input Processing & Desktop Mapping
tags:
  - architecture
  - input
  - dsp
---

Up: [[00 - Controller Hub Home]] | Prev: [[03 - Hardware & Polling Engine]] | Next: [[05 - Controls & Chord Reference]]

# Input Processing & Desktop Mapping

Controller Hub turns raw 16-bit XInput integers into smooth sub-pixel cursor motion, chord layers, and fail-safe synthetic OS inputs.

![[Diagrams/03 - Input Processing Pipeline.excalidraw#^as-image,padding=28|692]]

---

## 1. Signal Conditioning (`Input/InputProcessor.ahk`)

### Bitmask Edge Detection
- Stores `PreviousButtons` and `CurrentButtons` (`UShort` at buffer offset 4):
  - `PressedButtons := CurrentButtons & ~PreviousButtons` (rising edge)
  - `ReleasedButtons := ~CurrentButtons & PreviousButtons` (falling edge)
- Trigger edge flags (`LeftTriggerPressed/Released`, `RightTriggerPressed/Released`) compare byte offsets `6` and `7` against `ConfigManager.TriggerThreshold` (default `30`).

### Radial Deadzone & Rescaled Normalization
Instead of independent square X/Y deadzones (which create diagonal dead zones), `NormalizeStick()` computes Euclidean magnitude $M = \sqrt{x^2 + y^2}$:
- If $M \le \text{deadzone} \times 32767.0$: outputs `(0.0, 0.0)`.
- Otherwise rescales magnitude linearly from the deadzone boundary to `1.0`:
  $$\text{normalizedMag} = \min\left(1.0,\ \frac{M - D}{32767.0 - D}\right)$$
- Preserves exact angular direction via $(x/M, y/M) \times \text{normalizedMag}$.

---

## 2. Master Guide State Machine (`Input/GuideButton.ahk`)

Runs on every `Idle` and `Desktop` tick via `GuideButton.Process(isDown)`:
- **Hold ($\ge 750\text{ ms}$)**: Cancels tap timers immediately -> plays haptic pulse (`HapticManager.Pulse(38000, 38000, 90)`) -> toggles `SettingsWindow`.
- **Single Tap** *(after 240 ms multi-tap window)*: `ModeManager.ToggleIdleDesktop()`.
- **Double Tap** *($< 240\text{ ms}$)*: Plays lock rumble (`65535, 65535, 280 ms`), shows `"Locking Workstation..."` toast, and calls `user32\LockWorkStation`.
- While in `Idle` mode (`100 ms`), pressing Guide temporarily boosts polling to `20 ms` (hold timing) or `10 ms` (240 ms double-tap window), then restores `100 ms`.

---

## 3. Desktop Mapper DSP & Chords (`Input/InputMapper.ahk`)

### Right Stick: Non-Linear Cursor + Adaptive EMA + Sub-Pixel Accumulator
1. **Suspension Guard**: Frozen during `AltTabActive` or while `Back` is held (for Back + RS directional chords).
2. **Response Curve**: $curve = mag^{1.35}$ gives fine pixel precision near center and fast travel at full tilt.
3. **RT Turbo Multiplier**: When moving the right stick while **Start is NOT held**, Right Trigger scales speed continuously from `1.0x` to `3.0x` (`1.0 + (RT / 255.0) * 2.0`).
4. **Adaptive Exponential Moving Average (EMA)**:
   - $\alpha = 0.35 + (mag \times 0.50)$
   - Slow micro-aim ($\alpha \approx 0.35$): heavy jitter suppression.
   - Fast flick ($\alpha \approx 0.85$): near-instant raw tracking.
   - Center return resets `FilteredX/Y` and `MouseAccumX/Y` to `0.0` immediately (zero drift/slide).
5. **Sub-Pixel Accumulator**: Fractional deltas accumulate in `MouseAccumX/Y` until integer pixels are dispatched via `user32\mouse_event` (`0x0001`), preserving ultra-slow diagonal motion.

### Left Stick: Progressive Scroll + LT Turbo
- Suspended during `AltTabActive` or while `Start` is held (so `Start + LS` Desktop Switching doesn't scroll pages).
- **Vertical Progressive Ramp**: Starts at `1.0x` for the first `400 ms`, then smoothly ramps up to `2.5x` over `1200 ms` (`MOUSEEVENTF_WHEEL = 0x0800`).
- **Horizontal Scroll**: Left/Right stick tilt emits `MOUSEEVENTF_HWHEEL = 0x01000`.
- **LT Turbo**: Left Trigger multiplies scroll speed up to `3.0x`.

### Triggers When Sticks Are Stationary
- **Start Held**: `Start + RT/LT` steps **Windows Magnifier** zoom in (`#{NumpadAdd}`) / zoom out (`#{NumpadSub}`) with `320 ms` initial delay and `180 ms` repeat; suppresses volume and cursor turbo.
- **Start Released**: Progressive Volume Down (`LT`) / Up (`RT`) with `300 ms` initial delay, ramping across 3 stages:
  - `< 800 ms`: 1 step / `120 ms`
  - `800–1800 ms`: 1 step / `70 ms`
  - `> 1800 ms`: 2 steps / `50 ms`

### Chord Suppression Architecture
- **`Back` Hold Layer**:
  - `Back + A/X/Y/B`: Clipboard suite (`Ctrl+C`, `Ctrl+X`, `Ctrl+V`, `Del`) — sets `BackChordTriggered := true` and suppresses standard face tap/hold handlers.
  - `Back + RS Directions` (latched at $mag \ge 0.55$, re-arms at $< 0.25$): `Win+A` (Up), `Ctrl+Win+V` (Right), `Alt+A` (Down), `Ctrl+T` (Left).
  - Clean tap & release ($< 450\text{ ms}$, no chord): instant `{XButton1}`.
- **`Start` Hold Layer**:
  - `Start + D-Pad`: Window snapping (`#{Up}`, `#{Down}`, `#{Left}`, `#{Right}`).
  - `Start + LS Left/Right` (latched at $\pm 0.55$, re-arms $< 0.25$): Virtual desktop switch (`^#{Left}` / `^#{Right}`).
  - `Start + LS Click`: Move window to next monitor (`#+{Right}`).
  - `Start + LB`: Exit Windows Magnifier (`#{Esc}`).
  - `Start + RT/LT`: Magnifier Zoom In/Out.
  - Clean tap & release ($< 450\text{ ms}$, no chord): instant `{XButton2}`.

### D-Pad Dual-Mode Dispatch
- When `Start` is not held:
  - `StateManager.DpadMode == "Media"`: sends `{Blind}{Up/Down/Left/Right}`.
  - `StateManager.DpadMode == "Navigation"`: suppresses all synthetic arrow keys so native Windows / File Explorer driver input handles 1:1 navigation without double-stepping.
- Toggled exclusively in `Desktop` mode via **Double-Tap Y** (or System Tray).
