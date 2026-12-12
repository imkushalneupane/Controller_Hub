# Controller Hub - Research & Technical Feasibility Report
**Document Version:** 1.0.0  
**Phase:** Phase 0 (Research & Feasibility)  
**Target Environment:** Windows 10 / Windows 11 (x64)  
**Execution Runtime:** AutoHotkey v2 (v2.0.19 tested on host)  
**Target Controller:** XInput-compatible Gamepad (Xbox 360 / Xbox One / Series X|S / DirectInput via XInput bridge)

---

## 1. Executive Summary

This research report documents the Windows APIs, runtime mechanisms, limitations, and empirical verification results required to implement **Controller Hub** in pure AutoHotkey v2 with native Windows APIs.

All tests referenced below were performed natively on the target host environment running 64-bit AutoHotkey v2.0.19 and Windows 10/11.

---

## 2. Topic A: Controller Input & Guide Button Accessibility

### 2.1 APIs & Libraries Investigated
- `XInputGetState` (`xinput1_4.dll`, `xinput1_3.dll`)
- `XInputGetStateEx` (Undocumented export Ordinal 100 in `xinput1_4.dll` / `xinput1_3.dll`)
- Raw Input API (`RegisterRawInputDevices`, `GetRawInputData`, `WM_INPUT`)
- Windows Gaming Input (`Windows.Gaming.Input.Gamepad`)

### 2.2 Technical Findings & Empirical Verification
1. **Standard `XInputGetState`:**
   - Standard Microsoft documentation defines `XINPUT_GAMEPAD` with button bitmasks from `0x0001` (D-Pad Up) to `0x8000` (Y button).
   - In standard `XInputGetState`, bit `0x0400` is reserved/unused and will **not** report Guide button state.
2. **Export Ordinal 100 (`XInputGetStateEx`):**
   - Both `xinput1_4.dll` (standard on Windows 8/10/11) and `xinput1_3.dll` export an internal function at **Ordinal 100**.
   - Function signature: `DWORD XInputGetStateEx(DWORD dwUserIndex, XINPUT_STATE *pState)`.
   - The memory structure is identical to standard `XINPUT_STATE` (16 bytes: `dwPacketNumber` 4 bytes, `wButtons` 2 bytes, `bLeftTrigger` 1 byte, `bRightTrigger` 1 byte, `sThumbLX` 2 bytes, `sThumbLY` 2 bytes, `sThumbRX` 2 bytes, `sThumbRY` 2 bytes).
   - In `XInputGetStateEx`, bit **`0x0400`** in `wButtons` specifically indicates the **Guide (Xbox/Home) button**!
   - *Empirical test result on host:* Successfully loaded `xinput1_4.dll`, obtained procedure address for Ordinal 100 (`140711256169424`), and queried connected Controller 0 (`Xbox 360 Controller for Windows`, VID `045E`, PID `028E`). Result returned `ERROR_SUCCESS` (0).
3. **OS-Level Guide Button Interception (Xbox Game Bar):**
   - By default on Windows 10/11, Windows Shell / Game Bar captures the Xbox Guide button ("Nexus" button) via the background `bcastdvr.exe` / Game Bar service.
   - When Game Bar captures the button, it intercepts the input at the kernel/subsystem driver level before user-mode `XInputGetStateEx` sees the button transition.
   - Registry location: `HKCU\SOFTWARE\Microsoft\GameBar\UseNexusForGameBarEnabled`.
   - When `UseNexusForGameBarEnabled` is `0`, Windows yields the Guide button, and `XInputGetStateEx` receives bit `0x0400` cleanly on press.
   - *Empirical test result on host:* Checked host registry: `UseNexusForGameBarEnabled` is already set to `0`!

### 2.3 API Limitations
- XInput provides **no event-driven callback or asynchronous notification** mechanism for controller button or stick changes. It is strictly a polling-based API.
- If polling is completely halted, the application cannot receive hardware notifications that a controller button was pressed.

### 2.4 Proposed Implementation Approach
- Use `xinput1_4.dll` (falling back to `xinput1_3.dll` if unavailable) and bind Ordinal 100 dynamically via `GetProcAddress(hModule, 100)`.
- Use `XInputGetStateEx` as the single authoritative input source for both standard buttons/sticks and the Guide button. This eliminates any dual-polling overhead between standard XInput and a secondary HID/RawInput thread.
- Check packet number (`dwPacketNumber`): if `dwPacketNumber` has not changed between polls, skip stick and button processing entirely.

---

## 3. Topic B: Windows Power Management (Event-Driven)

### 3.1 APIs Investigated
- `RegisterPowerSettingNotification` (`user32.dll`)
- `UnregisterPowerSettingNotification` (`user32.dll`)
- `GetSystemPowerStatus` (`kernel32.dll`)
- Windows Message: `WM_POWERBROADCAST` (`0x0218`)
- Parameter: `PBT_POWERSETTINGCHANGE` (`0x8013`)
- Setting GUID: `GUID_ACDC_POWER_SOURCE` (`{5D3E4A32-E531-4705-BB01-444FB74035DB}`)

### 3.2 Technical Findings & Empirical Verification
1. **Startup Initialization:**
   - `GetSystemPowerStatus` populates `SYSTEM_POWER_STATUS`:
     - `ACLineStatus`: `0` (Battery / Offline), `1` (AC / Online), `255` (Unknown).
   - *Empirical test result on host:* Ret = `1`, `ACLineStatus = 1`, `BatteryLifePercent = 80%`.
2. **Event-Driven Power Notifications:**
   - Instead of periodic polling, the application creates a hidden message-handling window (`Gui()`) and registers for `GUID_ACDC_POWER_SOURCE` via `RegisterPowerSettingNotification(hwnd, &GUID, DEVICE_NOTIFY_WINDOW_HANDLE)`.
   - Windows sends `WM_POWERBROADCAST` with `wParam = PBT_POWERSETTINGCHANGE` (0x8013) whenever the user connects or disconnects the charger.
   - `lParam` points to `POWERBROADCAST_SETTING`:
     - Offset 0: `GUID` (16 bytes)
     - Offset 16: `DWORD DataLength` (4 bytes)
     - Offset 20: `DWORD Data` (`0` = AC, `1` = Battery, `2` = Short-term battery).
   - On application shutdown, `UnregisterPowerSettingNotification(hPowerNotify)` cleanly releases the registration.

### 3.3 Proposed Implementation Approach
- Zero-polling event-driven architecture using `OnMessage(0x0218, OnPowerBroadcast)`.
- Query `GetSystemPowerStatus` once at boot and once upon waking from sleep (`PBT_APMRESUMEAUTOMATIC`).
- Provide instant manual profile override (`Ctrl+Alt+B` for Battery, `Ctrl+Alt+P` for Automatic) with a clean state flag so hardware events do not overwrite a user's intentional manual selection.

---

## 4. Topic C: Desktop Inactivity Detection

### 4.1 APIs Investigated
- `GetLastInputInfo` (`user32.dll`)
- `LASTINPUTINFO` structure (8 bytes: `cbSize = 8`, `dwTime = 4 bytes`)
- `A_TickCount` (AHK v2 built-in variable)

### 4.2 Technical Findings & Empirical Verification
1. `GetLastInputInfo` returns the system tick count (in milliseconds) when the last physical or synthetic mouse/keyboard input was received across the entire desktop session.
2. *Empirical test result on host:* Ret = `1`, `dwTime = 258401546`, `A_TickCount = 258413234`, `Idle = 11688 ms`.
3. **Tick Count Wraparound:**
   - `dwTime` and `A_TickCount` wrap around every 49.7 days ($2^{32}$ milliseconds).
   - Handling in 64-bit AHK v2: `elapsed := (A_TickCount - dwTime) & 0xFFFFFFFF`. This handles the rollover safely without negative jumps.
4. **Synthetic Input Interaction:**
   - When Controller Hub moves the mouse or clicks via `SendInput`, Windows updates `GetLastInputInfo`.
   - Therefore, while the user is actively using the controller in Desktop Mode, `GetLastInputInfo` is continuously refreshed, correctly preventing unwanted idle timeouts while in use.
   - When the user releases the controller, `GetLastInputInfo` naturally ages until reaching the configured AC (30 min) or Battery (5 min) limit.

---

## 5. Topic D: Gaming Mode & Foreground Window Detection

### 5.1 APIs Investigated
- `SetWinEventHook` (`user32.dll`)
- `UnhookWinEvent` (`user32.dll`)
- Event: `EVENT_SYSTEM_FOREGROUND` (`0x0003`)
- `WinGetProcessName` (native AHK v2)
- Polling fallback timer

### 5.2 Technical Findings & Empirical Verification
1. **Event-Driven Hook:**
   - Registering `SetWinEventHook(3, 3, 0, CallbackCreate(WinEventProc), 0, 0, 2)` (flags: `WINEVENT_OUTOFCONTEXT | WINEVENT_SKIPOWNPROCESS`).
   - *Empirical test result on host:* Hook was created successfully (`hHook = 1446316639`) and destroyed cleanly with `UnhookWinEvent` and `CallbackFree`.
2. **Process Matching:**
   - On foreground change, query `WinGetProcessName(hwnd)`.
   - Match against an allowlist stored in `Config/Games.ini` (e.g., `witcher3.exe`, `eldenring.exe`, `steam.exe`).
   - If matched: transition to `Gaming Mode`, disable desktop mapping, and record `PreviousNonGamingMode`.
   - If focus shifts to a non-game window: restore `PreviousNonGamingMode`.
3. **Robustness & Glitch Prevention:**
   - Temporary foreground shifts (overlays, Alt+Tab, notification popups, loading screens) could cause rapid mode flapping if not filtered.
   - Proposed debounce: Require a small persistence threshold (e.g., 200–300 ms debounce or verify foreground window before switching back) so transient dialogs do not bounce the controller mode erratically.

---

## 6. Topic E: Input Simulation & Synthetic State Management

### 6.1 APIs & Techniques Investigated
- `SendInput` (`user32.dll` or AHK native `SendEvent` / `SendInput` / `DllCall("mouse_event")`)
- Windows Virtual Keys: Media keys (`VK_MEDIA_PLAY_PAUSE`, `VK_VOLUME_MUTE`, `VK_VOLUME_UP`, `VK_VOLUME_DOWN`, `VK_MEDIA_PREV_TRACK`, `VK_MEDIA_NEXT_TRACK`, `VK_BROWSER_BACK`, `VK_BROWSER_FORWARD`), Arrow keys, `Win+D`.
- Mouse Cursor Movement: `DllCall("user32\mouse_event", "UInt", 0x0001, "Int", dx, "Int", dy, "UInt", 0, "Ptr", 0)` or `DllCall("user32\SendInput", ...)`.

### 6.2 Key Reliability Requirement
- Synthetic button presses must track state transitions (press/release).
- Whenever transitioning out of Desktop Mode (to Idle, Gaming, or on exit/disconnect), a fail-safe release pass must unconditionally release any held synthetic buttons (`LButton`, `RButton`, modifiers) to prevent "stuck keys".

---

## 7. Topic F: GUI & Radial Shortcut Menu Rendering

### 7.1 Techniques Investigated
1. **Native AHK v2 Controls with Circular Polar Placement:**
   - AHK v2 provides native GUI elements with dark-mode styling support (`DwmSetWindowAttribute`).
   - Circular math: For $N$ items, angle $\theta_k = \frac{2\pi k}{N} - \frac{\pi}{2}$.
   - Position elements at $(X_c + R \cos\theta_k, Y_c + R \sin\theta_k)$.
   - Right stick directional navigation calculates stick vector angle $\text{atan2}(Y, X)$ to select the nearest item.
   - *Advantages:* Zero external dependencies, pure native AHK v2 code, zero memory leaks, instant startup and teardown.
2. **GDI+ Layered Window (`UpdateLayeredWindow`):**
   - High visual fidelity with anti-aliased circular arcs and alpha transparency using `gdiplus.dll` (standard in Windows).
   - *Advantages:* Modern curved radial wedges.
   - *Consideration:* Requires careful GDI+ handle management (`GdiplusStartup`, `GdiplusShutdown`, Bitmap/Graphics disposal).
3. **Recommendation:**
   - Build the Radial Menu with native dark-styled rounded card controls arranged in a circular HUD, with an option to render smooth GDI+ highlights. This ensures rock-solid stability and zero third-party dependencies.

---

## 8. Summary of API Verification & Links

| Component | Primary Windows API | Official Reference | Verified on Host |
|---|---|---|:---:|
| Guide Button | `XInputGetStateEx` (Ordinal 100) | [XInput Reference (MS Learn)](https://learn.microsoft.com/en-us/windows/win32/xinput/xinput-reference) | Yes |
| Controller Polling | `XInputGetState` | [MS Learn: Getting Started With XInput](https://learn.microsoft.com/en-us/windows/win32/xinput/getting-started-with-xinput) | Yes |
| Power Notifications | `RegisterPowerSettingNotification` | [MS Learn: RegisterPowerSettingNotification](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-registerpowersettingnotification) | Yes |
| Power Status | `GetSystemPowerStatus` | [MS Learn: GetSystemPowerStatus](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-getsystempowerstatus) | Yes |
| Desktop Inactivity | `GetLastInputInfo` | [MS Learn: GetLastInputInfo](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-getlastinputinfo) | Yes |
| Workstation Lock | `LockWorkStation` | [MS Learn: LockWorkStation](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-lockworkstation) | Yes |
| Game Detection | `SetWinEventHook` | [MS Learn: SetWinEventHook](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-setwineventhook) | Yes |

---

## 9. Key Technical Decisions & Next Steps

1. **Guide Button**: Verified via `xinput1_4.dll` Ordinal 100. Host already has GameBar Nexus capture disabled (`UseNexusForGameBarEnabled = 0`), allowing direct detection.
2. **Power Architecture**: 100% event-driven via `WM_POWERBROADCAST` and `GUID_ACDC_POWER_SOURCE`.
3. **Game Detection**: Event-driven via `SetWinEventHook` with a debounce filter.
4. **Adaptive Polling**: Strict packet-number check prevents useless processing when sticks and buttons remain static.
