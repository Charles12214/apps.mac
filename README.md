# apps.mac

**apps.mac** is the official native macOS launcher and auto-updater for the `appsdotmac` utility suite (`Workspace.mac`, `Playback.mac`, and upcoming `.mac` tools), built in Swift 6 and SwiftUI.

## Key Features

- **1-Click Install & Auto-Updates:** Fetches the latest GitHub Releases for every utility in the suite and installs or updates apps directly into `/Applications` (or `~/Applications`) with zero manual `.dmg` dragging.
- **Live Download Progress & Silent Mounting:** Streams `.dmg` downloads with live byte progress and cancel support, mounts disk images invisibly with `hdiutil`, terminates running app instances cleanly before replacement, and copies updates via `ditto`.
- **Installed & Not Installed Views:** Organizes your suite into clean `INSTALLED` and `NOT INSTALLED` sections with Grid/List layouts, sorting (`Name A–Z`, `Status`, `Recently Updated`), and instant search.
- **Release Notes Inspector:** View app highlights, installed bundle paths, download sizes, and full GitHub Release changelogs before updating.
- **Bundled Studio Typography:** Ships with bundled **Outfit**, **Instrument Serif**, and **Source Sans 3** (SIL Open Font License) alongside Light, Dark, and System macOS appearance support.
- **100% Free, Local & Private:** Zero accounts required, zero ads, and zero telemetry.

## Requirements

- macOS 14.0 or later
- Swift 6.0+ / Xcode Command Line Tools on macOS (for building from source)

## Installation

1. Download `apps.mac-1.0.0.dmg` (or `apps.mac-1.0.0.pkg`) from the [Releases](../../releases) page.
2. Open the disk image and drag **apps.mac.app** into your **Applications** folder (or run the `.pkg` installer).
3. **First Launch (Gatekeeper):** Because release builds are ad-hoc signed without an Apple Developer ID certificate, right-click (or Control-click) **apps.mac.app** in Applications, choose **Open**, and confirm **Open** on the prompt.

## Building from Source

```zsh
# Generate AppIcon.icns from Resources/Images/logo.png
swift generate_icon.swift

# Build apps.mac.app
./build_app.sh

# Build apps.mac.app plus apps.mac-1.0.0.dmg and apps.mac-1.0.0.pkg
./build_installer.sh
```

## License

See [`LICENSE`](LICENSE) for details. Bundled typography assets (`Instrument Serif`, `Outfit`, and `Source Sans 3`) are licensed under the SIL Open Font License 1.1.
