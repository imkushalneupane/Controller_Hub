# Controller Hub - System Architecture Specification
**Document Version:** 1.0.0  
**Phase:** Phase 0 (Research & Architecture)  
**Platform:** Windows 10 / Windows 11 (AutoHotkey v2)  

---

## 1. Architectural Philosophy & Core Constraints

Controller Hub is engineered as a high-efficiency, lightweight, modular personal Windows utility. It enforces:
1. **Strict Dependency Minimization:** Pure AutoHotkey v2 and native Windows Win32/XInput APIs only. No external runtimes, drivers, or bulky libraries.
2. **Event-Driven Where Feasible, Adaptive Polling Where Required:** Windows power transitions and foreground game detection are strictly event-driven. Controller hardware monitoring uses packet-aware adaptive polling with zero redundant work when inputs are stationary.
3. **Single Source of Truth (SSOT):** State is centralized in `StateManager` and mediated exclusively through `ModeManager` and `PowerManager`. No module modifies state out-of-band.
4. **Fail-Safe Synthetic State Invariant:** No synthetic key or mouse button may ever remain stuck in a down state upon mode transitions, controller disconnection, or script shutdown.

---

## 2. Operating Modes vs. Power Profiles

A core principle of Controller Hub is the orthogonal separation between the **Operating Mode** (what controller inputs do) and the **Power Profile** (how the engine tunes performance, polling rates, and timeouts).

```
                      +---------------------------------------+
                      |           CONTROLLER HUB              |
                      +---------------------------------------+
                                          |
                 +------------------------+------------------------+
                 |                                                 |
                 v                                                 v
     +-----------------------+                         +-----------------------+
     |    OPERATING MODES    |                         |    POWER PROFILES     |
     |   (Functional Role)   |                         |  (Engine Tuning/Rate) |
     +-----------------------+                         +-----------------------+
     | 1. IDLE               |                         | 1. AC POWER           |
     |    (Passive & Games)  |                         | 2. BATTERY POWER      |
     | 2. DESKTOP            |                         +-----------------------+
     |    (PC Control Emul.) |
     +-----------------------+
```

### 2.1 The Operating Modes

| Mode | Input Emulation | Guide Button Handling | Polling Target | Automatic Transition Trigger |
|---|---|---|---|---|
| **Mode 1: IDLE** *(Default)* | Completely disabled. Pass-through for normal games and desktop resting. | Active. Single-press -> Desktop; Double-press -> Lock Workstation. | Relaxed 100 ms monitoring interval (boosts to 10 ms on tap). | Guide single-press -> Desktop. |
| **Mode 2: DESKTOP** | Fully enabled. Sticks move mouse/scroll; triggers adjust volume; buttons map to desktop functions. | Active. Single-press -> Idle; Double-press -> Lock Workstation. | AC: 10 ms<br>Battery: 30 ms<br>Relaxed: 100 ms | Desktop inactivity timeout (AC: 30m, Bat: 5m) -> Idle.<br>Guide single-press -> Idle. |

### 2.2 The Two Power Profiles

Power profiles adjust performance parameters without changing operating modes.

| Parameter | AC Power Profile | Battery Power Profile |
|---|---|---|
| Active Polling Rate (Desktop Mode) | 10 ms | 30 ms |
| Mouse Stick Sensitivity | 24 | 18 |
| Desktop Inactivity Timeout | 30 minutes | 5 minutes |
| Power Source Detection | Automatic (`WM_POWERBROADCAST`) or Manual (`Ctrl+Alt+P`) | Automatic (`WM_POWERBROADCAST`) or Manual (`Ctrl+Alt+B`) |

### 2.3 Interaction Matrix

The active system state is the Cartesian product `(Mode, Profile)`:

| State Combination | Emulation Active | Polling Interval | Inactivity Timer | Transition on Game Launch |
|---|:---:|:---:|:---:|---|
| **(Idle, AC)** | No | 150 ms | Inactive | Saves `Idle`, enters `(Gaming, AC)` |
| **(Idle, Battery)** | No | 200 ms | Inactive | Saves `Idle`, enters `(Gaming, Battery)` |
| **(Desktop, AC)** | Yes | 10 ms | 30 min | Saves `Desktop`, enters `(Gaming, AC)` |
| **(Desktop, Battery)** | Yes | 30 ms | 5 min | Saves `Desktop`, enters `(Gaming, Battery)` |
| **(Gaming, AC)** | No | 150 ms | Inactive | Exiting game restores saved non-gaming mode on AC |
| **(Gaming, Battery)** | No | 200 ms | Inactive | Exiting game restores saved non-gaming mode on Battery |

---

## 3. Modular Architecture & Directory Layout

```
ControllerHub/
│
├── Main.ahk                           # Application entry point, initialization & shutdown lifecycle
│
├── Core/
│   ├── StateManager.ahk               # Centralized application state container (SSOT)
│   ├── ModeManager.ahk                # Mode transition coordinator, transition side-effects
│   ├── PowerManager.ahk               # AC/DC detection, power broadcast hook, manual override
│   ├── PollingManager.ahk             # Dynamic timer management, adaptive frequency scaling
│   ├── GameDetector.ahk               # WinEvent hook for foreground window & allowlist matching
│   └── InactivityManager.ahk          # GetLastInputInfo tracking, idle transition timer
│
├── Input/
│   ├── XInput.ahk                     # DllCall wrapper for XInputGetStateEx (Ordinal 100)
│   ├── ControllerManager.ahk          # Device discovery, connection status, packet caching
│   ├── InputProcessor.ahk             # Deadzone calculation, stick normalization, edge detection
│   ├── GuideButton.ahk                # Multi-press recognition state machine (single/double/triple)
│   └── InputMapper.ahk                # Synthetic mouse movement, scroll, keystroke, & media emission
│
├── GUI/
│   ├── SettingsWindow.ahk             # Dark-themed status & configuration GUI
│   ├── RadialMenu.ahk                 # Controller-navigated circular shortcut launcher HUD
│   ├── Notifications.ahk              # Lightweight non-stealing toast notification window
│   └── TrayManager.ahk                # System tray icon, status tooltip, and context menu
│
├── Config/
│   ├── ConfigManager.ahk              # INI reader/writer with schema validation & fallbacks
│   ├── Settings.ini                   # Persisted user preferences
│   └── Games.ini                      # Configured gaming executable allowlist
│
├── Assets/
│   └── Icons/                         # Tray & radial menu icon assets
│
└── docs/
    ├── RESEARCH.md                    # Windows API research and feasibility validation
    ├── ARCHITECTURE.md                # System design specification (this document)
    ├── TESTING.md                     # Test checklists, execution logs, and benchmarks
    └── CHANGELOG.md                   # Iteration history and version tracking
```

---

## 4. Subsystem Details & Data Flow

### 4.1 Input Flow Diagram

```
[Hardware Controller]
         |
         v
[Input/XInput.ahk] (DllCall XInputGetStateEx - Ordinal 100)
         |
         |--> dwPacketNumber identical? ---> (Yes) ---> SKIP (Zero Processing)
         |
         v (No)
[Input/InputProcessor.ahk]
         |
         |-- Guide Button Pressed? ---> [Input/GuideButton.ahk] (Multi-Press State Machine)
         |                                           |
         |                                           +--> Double Press: ModeManager.ToggleIdleDesktop()
         |                                           +--> Triple Press: LockWorkStation()
         |
         +-- Mode == Desktop? ---> [Input/InputMapper.ahk]
                                            |
                                            +--> Right Stick: Mouse Move (mouse_event / SendInput)
                                            +--> Left Stick: Vertical Wheel Scroll
                                            +--> Buttons: Clicks, Shortcuts, Media Keys
```

### 4.2 Guide Button Multi-Press Recognition Engine

To meet the requirement that:
- Single press = No action
- Double press = Toggle Idle / Desktop
- Triple press = Lock Windows workstation
- Fast and slow sequences are supported without blocking `Sleep` calls

A non-blocking state machine with an adaptive timeout timer (`SetTimer`) is employed:

```
        (Guide Pressed Event)
                  |
                  v
       +--------------------+
       | Increment PressCnt |
       +--------------------+
                  |
        PressCnt == 3?
         /          \
      (Yes)         (No)
       /              \
      v                v
[Trigger Lock]    [Start/Reset Recognition Window Timer (e.g. 350ms)]
[Reset PressCnt]       |
                       v
               (Timer Expires)
                       |
               PressCnt == 2?
                /          \
             (Yes)         (No)
              /              \
    [Toggle Desktop/Idle]    [Single Press: No Action]
    [Reset PressCnt]         [Reset PressCnt]
```

### 4.3 Desktop Mode Input Mapping Specification

| Input Control | Desktop Mode Function | Implementation Method |
|---|---|---|
| **Right Stick** | Mouse Cursor Movement | Exponential curve ($mag^{1.35}$) + Adaptive EMA filter + sub-pixel accumulator |
| **Left Stick** | Progressive Vertical & Horizontal Wheel Scroll | Progressive curve (1.0x to 2.5x on hold); Left Trigger (LT) turbo multiplier up to 3.0x |
| **Right Bumper (RB)** | Left Mouse Click | `SendInput("{LButton down/up}")` |
| **Left Bumper (LB)** | Tap: Right Mouse Click<br>Hold: Open Radial Shortcut Menu | Hold threshold ($\ge 350$ ms): non-blocking timestamp comparison |
| **A Button** | Tap: Media Play/Pause (or Alt-Tab Commit)<br>Hold ($\ge 350$ ms): Windows Touch Keyboard | COM `ITipInvocation::Toggle` |
| **B Button** | Tap: Toggle Alt-Tab Switcher<br>Hold ($\ge 400$ ms): Show Desktop (`Win + D`) | Non-blocking timestamp comparison |
| **X Button** | Tap: Volume Mute<br>Double-Tap: Close Tab (`Ctrl + W`)<br>Hold: Close App (`Alt + F4`) | Single-press timer with multi-tap window |
| **Y Button** | Tap: `f` (Search / Fullscreen toggle)<br>Double-Tap: Toggle D-Pad Mode (Media vs. Navigation)<br>Hold ($\ge 350$ ms): `F11` (Hardware Fullscreen) | Multi-tap window timer (`220ms`) |
| **Back Button** | Tap: Mouse XButton1 (`{XButton1}`)<br>Hold: System & Clipboard Chord Modifier | Non-blocking hold tracker |
| **Back (Hold) + A** | Copy (`Ctrl + C`) | `SendInput("^c")` |
| **Back (Hold) + X** | Cut (`Ctrl + X`) | `SendInput("^x")` |
| **Back (Hold) + Y** | Paste (`Ctrl + V`) | `SendInput("^v")` |
| **Back (Hold) + B** | Delete (`{Del}`) | `SendInput("{Del}")` |
| **Back (Hold) + RS Up** | Action Center / Quick Settings (`Win + A`) | `SendInput("#{a}")` |
| **Back (Hold) + RS Right** | Audio Output Device Switcher (`Ctrl + Win + V`) | `SendInput("^#v")` |
| **Back (Hold) + RS Down** | Quick Action (`Alt + A`) | `SendInput("!a")` |
| **Back (Hold) + RS Left** | New Browser Tab (`Ctrl + T`) | `SendInput("^t")` |
| **Start Button** | Tap: Mouse XButton2 (`{XButton2}`)<br>Hold: Window & Desktop Management Modifier | Non-blocking hold tracker |
| **Start + D-Pad Up** | Maximize Window | `SendInput("#{Up}")` |
| **Start + D-Pad Down** | Restore / Minimize Window | `SendInput("#{Down}")` |
| **Start + D-Pad Left** | Snap Window to Left Half | `SendInput("#{Left}")` |
| **Start + D-Pad Right** | Snap Window to Right Half | `SendInput("#{Right}")` |
| **Start + Left Stick Click** | Throw Window to Next Monitor | `SendInput("#+{Right}")` |
| **Start + Left Stick Left/Right** | Switch Virtual Desktops | `SendInput("^#{Left}")` / `SendInput("^#{Right}")` |
| **Start (Hold) + Right Trigger (RT)** | Magnifier Zoom In (`Win + +`) | `SendInput("#{NumpadAdd}")` |
| **Start (Hold) + Left Trigger (LT)** | Magnifier Zoom Out (`Win + -`) | `SendInput("#{NumpadSub}")` |
| **Start (Hold) + Left Bumper (LB)** | Close / Exit Magnifier (`Win + Esc`) | `SendInput("#{Esc}")` |
| **Left Stick Click** | Tap: Escape (`Esc`)<br>Hold ($\ge 350$ ms): Media Backward / Prev Track (`Media_Prev`) | Non-blocking timestamp comparison |
| **Right Stick Click** | Tap: Enter (`Enter`)<br>Hold ($\ge 350$ ms): Media Forward / Next Track (`Media_Next`) | Non-blocking timestamp comparison (instant `Enter`) |
| **Right Trigger (RT)** | Stationary: Progressive Volume Up<br>Moving: Cursor Turbo Speed (up to 3.0x) | Progressive hold interval (120ms -> 70ms -> 50ms with 2-step sweep) |
| **Left Trigger (LT)** | Stationary: Progressive Volume Down<br>Moving: Scroll Turbo Speed (up to 3.0x) | Progressive hold interval (120ms -> 70ms -> 50ms with 2-step sweep) |
| **D-Pad (Arrows)** | **Media Mode (Default)**: Arrow Keys (`{Blind}{Up/Down/Left/Right}`)<br>**Navigation Mode**: Synthetic arrows off (clean Explorer navigation) | State-driven conditional dispatch |

### 4.4 Inactivity & Power Event Coordination

```
[Windows OS Engine]
         |
         |--- Charger Plugged/Unplugged ---> WM_POWERBROADCAST (0x0218)
         |                                              |
         |                                              v
         |                                      [PowerManager.ahk]
         |                                              |
         |                                              v
         |                                      Update Polling Rates & Inactivity Limit
         |
         |--- Active Desktop Use (GetLastInputInfo)
         |                                              |
         |                                              v
         |                                      [InactivityManager.ahk]
         |                                              |
         |                                   Elapsed > Limit && Mode == Desktop?
         |                                              |
         |                                              v (Yes)
         |                                      ModeManager.SetMode("Idle")
         |
         |--- Foreground Window Changed ---> EVENT_SYSTEM_FOREGROUND (0x0003)
                                                        |
                                                        v
                                                [GameDetector.ahk]
                                                        |
                                                Executable in Games.ini?
                                                 /                  \
                                              (Yes)                 (No)
                                               /                      \
                                    SetMode("Gaming")      Restore PreviousNonGamingMode
```

### 4.5 Smart Adaptive Polling & Battery Preservation

To maximize battery efficiency and prevent unnecessary CPU wakeups:
1. **Dynamic Frequency Scaling (Decay Model):**
   - In **Desktop Mode**, when the user is actively manipulating sticks or holding buttons, polling runs at the target active frequency (10 ms on AC, 30 ms on Battery).
   - If sticks remain inside the deadzone and no buttons are pressed for 2.0 seconds (`InactivityDecayMs`), polling frequency drops automatically to relaxed monitoring (100–150 ms).
   - The instant `dwPacketNumber` changes or stick values exceed the deadzone, polling ramps back up to active speed immediately within a single tick.
2. **Hold vs. Click Evaluation Without Busy-Waiting:**
   - Determining whether a button (such as LB) is a tap or a hold NEVER uses blocking loops, high-frequency spinlocks, or dedicated polling timers.
   - The tick timestamp when the button was pressed (`lbDownTick := A_TickCount`) is recorded.
   - On release: if `(A_TickCount - lbDownTick) < HoldThresholdMs`, emit Right Click.
   - If held >= `HoldThresholdMs`, the action (opening Radial Menu) is dispatched once and flagged as triggered.
   - If no other buttons or sticks are moving, no high-frequency timer is spun up while simply waiting.
3. **Idle and Gaming Mode Suspension:**
   - In **Idle Mode**, high-frequency desktop polling is completely stopped. Only a relaxed monitoring timer (150–200 ms) checks for Guide multi-press.
   - In **Gaming Mode**, desktop input emulation and high-frequency polling are halted entirely, preserving battery and ensuring zero interference with native game controller input.


---

## 5. Configuration Architecture

### 5.1 `Config/Settings.ini` Schema

```ini
[Controller]
Deadzone=0.20
TriggerThreshold=30
InvertVerticalMouse=0
MultiPressWindowMs=350

[Mouse]
AC_Sensitivity=10
Battery_Sensitivity=8
ScrollSpeed=1

[Polling]
AC_DesktopMs=10
Battery_DesktopMs=30
IdleMs=150
GamingMs=150

[Inactivity]
AC_TimeoutMinutes=30
Battery_TimeoutMinutes=5

[RadialMenu]
Item1_Label=Browser
Item1_Path=C:\Program Files\Google\Chrome\Application\chrome.exe
Item2_Label=Explorer
Item2_Path=explorer.exe
Item3_Label=Task Manager
Item3_Path=taskmgr.exe
Item4_Label=Settings
Item4_Path=ms-settings:
```

### 5.2 `Config/Games.ini` Schema

```ini
[Games]
witcher3.exe=The Witcher 3
eldenring.exe=Elden Ring
cyberpunk2077.exe=Cyberpunk 2077
steam.exe=Steam Big Picture
retroarch.exe=RetroArch
```

---

## 6. Fail-Safe State & Resource Disposal Guarantees

1. **Synthetic Input Neutralization (`InputMapper.EmergencyReleaseAll()`):**
   - Whenever any mode transition occurs (especially to Idle or Gaming), or upon script shutdown or controller disconnection, the application executes:
     - Mouse release: `LButton` up, `RButton` up, `MButton` up.
     - Keyboard release: `Ctrl` up, `Shift` up, `Alt` up, `Win` up, Arrow keys up.
2. **WinEvent Hook Cleanup:**
   - On shutdown, `UnhookWinEvent(hHook)` and `CallbackFree(cb)` are called unconditionally in `OnExit`.
3. **Power Notification Cleanup:**
   - On shutdown, `UnregisterPowerSettingNotification(hPowerNotify)` is invoked.
4. **Timer Teardown:**
   - `PollingManager.StopAll()` disables any active `SetTimer` instances, preventing timer pile-up.

---

## 7. Unresolved Questions & Decisions for User Approval

Before proceeding to **Phase 1 (Foundation)** implementation, the following decisions are presented for user confirmation:

1. **Radial Menu Invocation Trigger:**
   - The spec states that Guide single-press must have no action, double-press toggles Idle/Desktop, and triple-press locks the workstation.
   - For opening the Radial Shortcut Menu in Desktop Mode, we propose using **Left Stick Click + Right Stick Click simultaneously** (or a configurable controller combination such as **Back + Start**, or a dedicated keyboard shortcut `Ctrl+Alt+R` during development).
   - *Question for User:* Is **Back + Start** or **Thumbsticks Click (LS+RS)** your preferred controller shortcut to summon the Radial Menu in Desktop Mode?
2. **Game Window Debounce Timing:**
   - When switching out of a game momentarily (e.g. Steam notification or background pop-up), a 300 ms debounce filter is planned so the application does not prematurely toggle back to Desktop Mode before confirming the game actually lost focus.
3. **Tray Icon Feedback:**
   - Standard Windows tray icon will display current status tooltip (e.g., `Controller Hub [Desktop - AC]`).
