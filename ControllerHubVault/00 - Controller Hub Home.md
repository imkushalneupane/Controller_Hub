---
title: Controller Hub — Vault Home
tags:
  - controller-hub
  - moc
  - architecture
---

# Controller Hub — Architecture & Knowledge Vault

**Controller Hub** is a lightweight, modular Windows 10/11 desktop navigation and couch-control engine written in pure **AutoHotkey v2** using native **Win32**, **XInput**, **GDI+**, and **COM** APIs.

---

## Visual System Blueprints (Excalidraw)

> [!TIP]
> Open any diagram below in **Excalidraw View** to pan, zoom, and click component boxes directly to jump to their linked architecture notes.

- ![[Diagrams/01 - High Level System Architecture.excalidraw]]
- ![[Diagrams/02 - State Machine & Power Lifecycle.excalidraw]]
- ![[Diagrams/03 - Input Processing Pipeline.excalidraw]]

---

## Architecture Notes

| Note | Scope | Key Modules Covered |
| :--- | :--- | :--- |
| [[01 - System Architecture Overview]] | Design philosophy, layered architecture, module map | `Main.ahk`, all folders |
| [[02 - Lifecycle & State Machine]] | Boot lifecycle, Operating Modes, Power Profiles, SSOT event bus | `StateManager`, `ModeManager` |
| [[03 - Hardware & Polling Engine]] | XInput Ordinal 100, event-driven attach/detach, adaptive decay, EcoQoS, RAM trimming | `XInput`, `ControllerManager`, `PollingManager`, `PowerManager`, `InactivityManager` |
| [[04 - Input Processing & Desktop Mapping]] | Deadzones, EMA cursor filter, progressive scrolling/volume, chords, safety guarantees | `InputProcessor`, `GuideButton`, `InputMapper` |
| [[05 - Controls & Chord Reference]] | Complete button, tap, double-tap, hold, and chord quick-reference | `GuideButton`, `InputMapper`, `Main.ahk` hotkeys |
| [[06 - GUI, GDI+ HUD & Config]] | Layered Radial HUD, 2D Stick Radar, notifications, haptics, INI config | `RadialMenu`, `SettingsWindow`, `Notifications`, `TrayManager`, `HapticManager`, `GdipHelper`, `ConfigManager` |

---

## Core Design Pillars

1. **Single Source of Truth (`StateManager`)** — Mode, power profile, hardware presence, radial visibility, D-Pad mode, and settings state live in one central observer bus.
2. **Zero Wasted Cycles** — Event-driven `WM_DEVICECHANGE` wakeup in `AbsoluteIdle` (0% CPU), single-register `PollGuideOnly()` in `Idle` (~100 ms), `dwPacketNumber` packet deduplication, and `EmptyWorkingSet` RAM trimming (~3.5–5 MB).
3. **Ergonomic Non-Blocking Input** — Timestamp-based tap vs. hold detection (no blocking `Sleep` loops), $mag^{1.35}$ + adaptive EMA cursor smoothing, and dual D-Pad modes (`Media` vs. `Navigation`).
4. **Fail-Safe Synthetic Input Guarantee** — Mode transitions, controller disconnects, and exits call `EmergencyReleaseAll()` / `ReleaseSyntheticInputs()` so modifier or mouse keys never get stuck down.
