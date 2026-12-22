# PulseNotch

A native, pure-black **Dynamic Island** for macOS built with SwiftUI, AppKit, and Swift Package Manager — zero external dependencies and zero private frameworks.

## Features

- **Pure-black Dynamic Island shell** — Concave ears hug the physical MacBook notch (or render as a sleek floating top-edge pill on non-notched / external displays).
- **Hover to expand, click away to collapse** — Smooth spring animation, `Esc` to close, click-away collapse, and a Pin button when you want to keep it open.
- **6 built-in tabs**:
  - **Music** — Spotify & Apple Music playback controls, artwork, animated equalizer, and interactive scrubber (uses public Apple Events — never launches closed players).
  - **File Shelf** — Drag files onto the notch to auto-expand the shelf, stash them persistently, drag back out, open, reveal in Finder, or AirDrop/Share.
  - **Clipboard** — Searchable history of your last 30 copied text items with pin support and one-click re-copy.
  - **Stats** — Live CPU & memory sparklines (Mach `host_statistics`) plus battery percentage & charging ring (IOKit).
  - **Timer** — Focus/Break Pomodoro ring with `5m`, `15m`, `25m`, `45m` presets, live countdown in the collapsed notch ear, chime, and completion notification.
  - **Calendar** — Upcoming meetings with live countdowns (shown in the notch ear within 30 min) and one-click **Join** buttons for Zoom / Google Meet / Teams links.
- **Menu bar icon** — Jump to any tab, pin/unpin, switch displays on multi-monitor setups, or quit.

## Requirements

- macOS 14.0 (Sonoma) or later
- Swift 5.9+ (Xcode 15+ or Xcode Command Line Tools)

## Quick Start

### Option 1: Run directly with SwiftPM
```bash
cd PulseNotch
swift run
```

### Option 2: Open in Xcode
```bash
open Package.swift
```
Select the **PulseNotch** scheme and hit **Run** (`⌘R`).

### Option 3: Package as a standalone `PulseNotch.app`
Packaging as an `.app` bundle enables proper macOS Calendar permissions and native completion notifications:
```bash
./scripts/bundle.sh
open PulseNotch.app
```

## Permissions

When running `PulseNotch.app`, macOS may prompt for:
1. **Automation** (Spotify / Apple Music) — for Now Playing info and playback controls.
2. **Calendars** — to display upcoming events and meeting links in the Calendar tab.

> Tip: Because `PulseNotch.app` is ad-hoc signed, macOS permissions reset if you rebuild with a new signature. Keep the same bundle if you want permissions to stick.
