<div align="center">
  <img src="ClickAgain/Resources/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" width="112" height="112" alt="ClickAgain App Icon" />
  <h1>ClickAgain</h1>
  <p><strong>Click an active app's Dock icon again to minimize or hide it — plus middle-click to open a new window, bringing Windows taskbar muscle memory natively to macOS.</strong></p>

  <p>
    <a href="https://github.com/qingtengCHINA/ClickAgain/releases/latest">
      <img src="https://img.shields.io/github/v/release/qingtengCHINA/ClickAgain?style=flat-square&color=2563EB&label=Release" alt="Latest Release" />
    </a>
    <img src="https://img.shields.io/badge/macOS-14.0%2B-111827?style=flat-square&logo=apple&logoColor=white" alt="macOS 14.0+" />
    <img src="https://img.shields.io/badge/Swift-6.0-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6.0" />
    <a href="LICENSE">
      <img src="https://img.shields.io/badge/License-MIT-10B981?style=flat-square" alt="MIT License" />
    </a>
  </p>

  <p>
    <strong>English</strong> ·
    <a href="README.zh-CN.md">简体中文</a> ·
    <a href="README.ja.md">日本語</a> ·
    <a href="README.ko.md">한국어</a> ·
    <a href="README.ru.md">Русский</a> ·
    <a href="README.es.md">Español</a> ·
    <a href="README.fr.md">Français</a>
  </p>

  <p>
    <a href="https://github.com/qingtengCHINA/ClickAgain/releases/latest">Download DMG</a> ·
    <a href="https://clickagain.qingtengstudio.com/">Website</a> ·
    <a href="https://qingtengstudio.com/">QingTengStudio</a> ·
    <a href="https://github.com/qingtengCHINA/ClickAgain/issues">Report an Issue</a>
  </p>
</div>

---

## Why ClickAgain?

On Windows, clicking an already-active app on the taskbar minimizes it right back out of the way, and middle-clicking opens a fresh window. On macOS, clicking the frontmost app's Dock icon does nothing — forcing you to hunt for the tiny yellow traffic light or reach for `⌘M` / `⌘H`.

**ClickAgain** solves this with a tiny, native Swift 6 menu bar app developed by **[QingTengStudio](https://qingtengstudio.com/)**.

| Action | Default macOS | With ClickAgain |
| :--- | :--- | :--- |
| Click a background app in Dock | Brings app to front | Brings app to front *(unchanged)* |
| Click the **already-active** app in Dock | Does nothing | **Minimizes windows or hides the app** |
| Click an active app with **0 visible windows** | Reopens / unminimizes one window | **Restores every window ClickAgain minimized, all at once** |
| **Middle-click** any app icon in Dock *(optional)* | Does nothing | **Opens a new window (or launches the app)** |
| Drag, long-press, or `⌘`/`⌥`/`⌃`/`⇧` + Click | Native Dock gesture | Native Dock gesture *(unchanged)* |

---

## Features

- **Dual Collapse Modes**
  - **Minimize Windows**: Collapses every visible standard window on the current Space **at the same instant** with macOS's native Genie/Scale animation (no window-by-window staggering), skips native fullscreen windows gracefully, and optionally falls back to Hide for unminimizable windows. Collapsed windows are all restored together in one shot on the next Dock click.
  - **Hide Application**: Instantly hides the entire app to the background (equivalent to `⌘H`) without creating extra minimized window thumbnails on the right side of the Dock.
- **Middle-Click Dock Icon to Open a New Window** *(opt-in in Settings, off by default)*
  - Middle-click Finder, Safari, Chrome, Edge, VS Code, or other Dock icons to immediately open a new window — or launch the app if it is not running.
  - Reuses Accessibility (`AXMenuBar`) with smart menu matching (skips Incognito/Private/New Tab/New Folder and hits `⌘⇧N` in VS Code) plus a `postToPid` `⌘N` fallback — **zero extra Automation permission prompts**.
- **Customizable Status Trio Menu Bar Icon**
  - Switch between ClickAgain's classic Dock icon and live **iPhone Duo / Status Trio** combined status icons showing real-time Battery, Wi-Fi, Volume, and Input Source — with **5 curated presets** and **4 customization dimensions** (Circle / Rounded Square / Sharp Square, Wi-Fi / Battery % / Input Source, Dots / Continuous Arc volume, Top Charging Bolt / Top % / None). Clicking the icon still opens ClickAgain's control panel.
- **Minimize All Windows with One Hotkey**
  - One keystroke sweeps every visible standard window on the current Space into the Dock **simultaneously**. Defaults to `⌃⌥Esc` (switchable to `⌘⌥⌃M`, `⌘⌥⌃Esc`, or a custom recorded shortcut, off by default), built on Carbon global hotkeys with zero extra permissions.
- **Streamlined Native Menu Bar UI & One-Click Updates**
  - Focused, clutter-free SwiftUI + AppKit (`LSUIElement`) popover with one-tap mode switching, real-time GitHub Release checker & one-click atomic upgrade, per-app exclusion list, and native `SMAppService` Launch at Login.
- **Private & Local-Only**
  - Requires only macOS **Accessibility** permission. No analytics, no telemetry, and no background network traffic beyond optional GitHub Release checks.

---

## Installation

### Homebrew (Recommended)

```zsh
brew install --cask qingtengCHINA/tap/clickagain
```

### Direct Download (Developer ID Signed & Apple Notarized)

1. Download the latest Universal `ClickAgain-x.x.x.dmg` (Apple Silicon + Intel) from [GitHub Releases](https://github.com/qingtengCHINA/ClickAgain/releases/latest).
2. Open the DMG and drag **ClickAgain** into the **Applications** folder.
3. Launch **ClickAgain** and grant permission in **System Settings → Privacy & Security → Accessibility**. It activates immediately without restarting.

> **Pro Tip**: Enable **System Settings → Desktop & Dock → Minimize windows into application icon** alongside ClickAgain's **Minimize Windows** mode for the closest possible Windows taskbar experience.

---

## Requirements

- macOS 14.0 (Sonoma) or later (Universal: Apple Silicon & Intel)
- Accessibility permission (`AXIsProcessTrusted`)

---

## Build from Source

```zsh
# Install XcodeGen (if not installed)
brew install xcodegen

# Build Release ClickAgain.app (pass --install to copy into /Applications)
./scripts/build.sh

# Run Swift Testing unit test suite
xcodebuild -project ClickAgain.xcodeproj -scheme ClickAgain -configuration Debug -derivedDataPath build test

# Build the Retina-styled installer DMG (outputs dist/ClickAgain-<version>.dmg)
./scripts/package_dmg.sh
```

---

## Project Architecture

```text
ClickAgain/
├── App/          # App entry point, @Observable AppState coordinator, SMAppService Launch at Login
├── Core/         # CGEventTap engine, Dock AX inspector, pure decision policy, Carbon hotkey, window/new-window controller, Status Trio renderer & monitor, GitHub updater
├── Storage/      # UserDefaults-backed PreferencesStore & excluded app entries
├── UI/           # Streamlined Menu Bar popover, 4-tab Settings window, reusable components
└── Resources/    # Info.plist (LSUIElement), Entitlements, AppIcon asset catalog
ClickAgainTests/  # Swift Testing unit tests (decision policy, restore-all, middle-click, Status Trio icons, hotkeys & updater)
scripts/          # App icon renderer, Retina DMG artwork generator, build & create-dmg packaging scripts
```

---

## Acknowledgments & Inspiration

- **Open Source Acknowledgments**: The iPhone Duo combined menu bar icon geometry and multi-style visual design are adapted from **[Status Trio](https://github.com/lingyired/status-trio)** (`lingyired/status-trio`), licensed under the [Apache License 2.0](https://github.com/lingyired/status-trio/blob/main/LICENSE).
- **Inspiration**: Product & design inspiration provided by **[Panstanic](https://www.panstanic.com)**.

---

## Author & License

Crafted with care by **[QingTengStudio](https://qingtengstudio.com/)**.  
Released under the [MIT License](LICENSE).
