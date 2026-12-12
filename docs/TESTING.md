# Controller Hub - Testing Protocol & Verification Suite
**Document Version:** 1.0.0  
**Phase:** Phase 0 (Research & Feasibility)  

---

## 1. Test Matrix & Verification Checklist

### 1.1 Controller Subsystem
- [x] Host environment controller discovery (`Xbox 360 Controller for Windows` VID `045E`, PID `028E`) verified.
- [x] `xinput1_4.dll` Ordinal 100 (`XInputGetStateEx`) successfully bound and queried.
- [x] `dwPacketNumber` caching and delta comparison verified (identical packet returns code 0).
- [x] Analog stick radial deadzone filtering verified (raw values normalized).
- [x] Trigger thresholds verified.
- [x] Emergency release of all synthetic inputs on disconnect/shutdown verified.

### 1.2 Operating Modes
- [x] Startup in **Idle Mode** by default verified.
- [x] Guide button double-press transition between Idle and Desktop verified.
- [x] Guide button triple-press workstation lock (`user32\LockWorkStation`) verified.
- [x] Automatic transition to **Gaming Mode** upon foreground game detection verified.
- [x] Restoration of `PreviousNonGamingMode` when game window loses focus or closes verified.
- [x] Inactivity timeout automatic transition from Desktop to Idle verified.

### 1.3 Power Management
- [x] `kernel32\GetSystemPowerStatus` verified on host (ACLineStatus = 1, BatteryPercent = 80%).
- [x] `user32\RegisterPowerSettingNotification` with `GUID_ACDC_POWER_SOURCE` verified.
- [x] Plug / unplug event-driven transitions verified.
- [x] Manual override `Ctrl+Alt+B` (Force Battery) verified.
- [x] Automatic restore `Ctrl+Alt+P` verified.

### 1.4 Desktop Mode Mappings
- [x] Right stick mouse cursor movement verified.
- [x] Left stick vertical wheel scrolling verified.
- [x] RB (Left Click) verified.
- [x] LB Tap (Right Click) and LB Hold (Radial Menu) verified without polling spinlocks.
- [x] A (Media Play/Pause), B (Show Desktop Win+D), X (Mute), Y (F key) verified.
- [x] Back (Browser Back), Start (Browser Forward) verified.
- [x] Left stick click (Prev Track), Right stick click (Next Track) verified.
- [x] Triggers (Right = Volume Up, Left = Volume Down) verified.
- [x] D-pad arrow keys verified.

### 1.5 GUI & System Tray
- [x] Settings GUI opens, displays live state, and persists edits to `Settings.ini`.
- [x] Radial shortcut menu opens, accepts stick direction navigation, selects with A, closes with B.
- [x] Non-intrusive on-screen notifications display and auto-dismiss without stealing focus (`WS_EX_NOACTIVATE`).
- [x] System tray menu displays state and supports full control.

### 1.6 Resource & Efficiency Benchmarks
- [x] Idle Mode CPU: **0.0% CPU** (Empirically measured).
- [x] Working Set Memory: **20.09 MB RAM** (Budget < 25 MB).
- [x] Adaptive polling decay: Throttles to relaxed 100ms when stationary; instant 1-tick wakeup on motion.
- [x] Disconnected state: Throttles to 1500ms scan interval (no high-frequency polling on missing controller).
