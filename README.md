[English](README.md) | [繁體中文](README.zh-TW.md)

# AirDrop Float

A lightweight, zero-dependency macOS menu bar app and floating drop target written in a single Swift 6 AppKit file. Drag files, folders, URLs, or text onto the frosted-glass HUD panel or the menu bar icon to invoke the native macOS AirDrop sheet immediately—without switching to Finder or digging through context menus.

## Overview

AirDrop Float runs unobtrusively as an `LSUIElement` menu bar utility (no Dock icon) with a borderless, non-activating `108 × 108 pt` floating drop target (`NSPanel`). By default, it automatically appears next to your cursor whenever you start dragging shareable content and fades away once you release or finish sharing. You can also switch to Always Visible mode and park the panel anywhere on your screen.

> **Note:** The current in-app UI labels and default `.app` bundle name (`隔空投送懸浮窗.app`) are localized in Traditional Chinese (`zh-Hant`), while the source code is a clean, single-file `App.swift` that is easy to customize or localize.

## Features

- **Dual Drop Targets**: Drop files, folders, URLs, or plain text onto either the floating panel or the menu bar status icon.
- **Auto-Show on Drag (Default)**: Detects system drag sessions via `NSEvent` monitors and `NSPasteboard(name: .drag)`, smoothly appearing beside the cursor without stealing foreground window focus, then auto-dismissing after release or completion.
- **Always Visible Mode**: Pin the floating panel across all Spaces and full-screen apps (`canJoinAllSpaces`, `fullScreenAuxiliary`), reposition it freely by dragging, and persist its position automatically.
- **One-Click Multi-File Picker**: Click the floating panel (or choose from the menu) to open a native `NSOpenPanel` supporting multi-file and folder selection.
- **Pure Native macOS Integration**: Built exclusively with `AppKit`, `OSLog`, and `ServiceManagement` (`SMAppService` Login Item support)—zero third-party dependencies, full respect for macOS Reduce Motion accessibility settings.

## Screenshots

![AirDrop Float floating drop panel states: Ready, Drag Hover, and Transfer Complete](docs/screenshots/floating-panel-states.png)

![AirDrop Float menu bar status icon states, context menu, and supported demo payloads](docs/screenshots/menubar-and-menu.png)

> *Rendered offscreen using native AppKit geometry and SF Symbols over a synthetic backdrop with demo payloads—no real desktop or personal data.*

## Requirements

- **macOS**: macOS 14.0 (Sonoma) or later (builds natively for Apple Silicon `arm64` or Intel `x86_64`)
- **Build Tools**: Xcode Command Line Tools with Swift 6 compiler and macOS SDK (`xcode-select --install`)

## Installation / Build

### 1. Build and Install to `/Applications` (Recommended)

```bash
chmod +x build.sh install.sh launch.command
./install.sh
```

`install.sh` compiles the binary, assembles and ad-hoc signs the bundle, and copies it to `/Applications/隔空投送懸浮窗.app`. To prevent accidental overwrites, it aborts if an existing bundle is already present at the destination.

### 2. Build Locally Without Installing

```bash
./build.sh
```

Outputs the signed bundle to `./build/隔空投送懸浮窗.app`.

### 3. Launch

- Double-click `launch.command` in Finder (prefers `/Applications/隔空投送懸浮窗.app`, falling back to `./build/隔空投送懸浮窗.app`), or
- Open the installed app directly from `/Applications`.

### 4. Upgrading an Existing Installation

Because `install.sh` never overwrites an existing bundle automatically:

1. Right-click the menu bar icon (or floating panel) and choose **結束 (Quit)**.
2. Move the existing `/Applications/隔空投送懸浮窗.app` out of `/Applications`.
3. Re-run `./install.sh`.
4. Verify your **登入時啟動 (Launch at Login)** setting in the menu.

## Usage

- **Drag & Drop to AirDrop**: Drag any file, folder, URL, or selected text onto the floating HUD panel or the menu bar icon, then pick a recipient in the native macOS AirDrop sheet.
- **Click to Pick Files**: Single-click the floating panel—or pick **選擇檔案傳送… (Choose Files to Send…)** from the menu—to select multiple files or folders at once.
- **Switch Display Modes**:
  - **拖曳時自動出現 (Auto-show on Drag, default)**: Appears near the cursor while dragging shareable items and dismisses automatically after release or transfer.
  - **常駐顯示 (Always Visible)**: Keeps the panel visible on screen; drag it (> 4 pt) to reposition and save coordinates to `UserDefaults`.
- **Menu Bar Controls**:
  - **Left-click**: Manually toggle panel visibility (solid circle icon = visible, outline wave icon = hidden).
  - **Right-click (or Control-click)**: Open the context menu (also available by right-clicking the floating panel).
  - **Command-drag**: Reorder the icon in the macOS menu bar.
- **Launch at Login (`SMAppService`)**:
  - After installing to `/Applications`, toggle **登入時啟動 (Launch at Login)** in the menu, or run:
    ```bash
    open "/Applications/隔空投送懸浮窗.app" --args --register-login
    ```
  - If macOS prompts for approval, enable it in **System Settings → General → Login Items & Extensions**.

## Architecture & Project Files

| File | Description |
| --- | --- |
| `App.swift` | Complete single-file Swift 6 source (`DropTarget`, `DropView`, `AppDelegate`) using only `AppKit`, `OSLog`, and `ServiceManagement` |
| `Info.plist` | macOS app bundle metadata (Bundle ID: `io.github.airdropfloat.app`, `LSMinimumSystemVersion = 14.0`, `LSUIElement = true`) |
| `build.sh` | Compiles `App.swift` with `swiftc -swift-version 6`, assembles `build/隔空投送懸浮窗.app`, ad-hoc signs, and verifies with `codesign --verify --strict` |
| `install.sh` | Runs `build.sh` and safely copies the verified bundle into `/Applications` without overwriting existing files |
| `launch.command` | Double-clickable shell launcher targeting `/Applications` first, then `./build/` |
| `docs/screenshots/` | Sanitized offscreen UI preview screenshots |
| `LICENSE` | MIT License |

## Privacy & Security

- **100% Local & Zero Telemetry**: No network connections, analytics, crash reporters, or third-party packages.
- **Native AirDrop Delegation**: File and text transfers are delegated entirely to macOS `NSSharingService(named: .sendViaAirDrop)`.
- **Minimal Drag Inspection**: Auto-show mode monitors mouse drag events and checks only `NSPasteboard(name: .drag).changeCount` and available pasteboard types (`.fileURL`, `.URL`, `.string`) before a drop occurs. Dropped payloads are read only when explicitly released onto the drop target.
- **Clean System Logging**: Uses `OSLog` (`subsystem: io.github.airdropfloat.app`) to record operational states and item counts—never file paths or dropped contents.
- **Local Preferences Only**: Stores only panel origin, hidden state, and display mode flags in `UserDefaults`.

## Troubleshooting

- **Recipient device does not appear**: Discovery and transport are handled entirely by macOS AirDrop. Ensure Wi-Fi, Bluetooth, and AirDrop receiving settings are enabled on both devices.
- **Auto-show panel does not appear for certain drags**: The panel activates only when the drag pasteboard advertises `.fileURL`, `.URL`, or `.string`; actual transferability is determined by `NSSharingService`.
- **Login Item shows a mixed state (`-`) or fails to register**: `SMAppService.mainApp` requires the app to be launched from `/Applications/隔空投送懸浮窗.app` and approved under **System Settings → General → Login Items & Extensions**.
- **Inspect live debug logs**:
  ```bash
  log stream --info --predicate 'subsystem == "io.github.airdropfloat.app"'
  ```

## License

This project is licensed under the [MIT License](LICENSE) — `Copyright (c) 2026 Contributors`.
