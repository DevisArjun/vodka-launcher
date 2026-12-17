# Contributing to VODKA Launcher

Contributions are welcome! Here is how to set up, test, and submit changes.

## Prerequisites

- Apple Silicon Mac running macOS 14.0+
- Xcode or Command Line Tools (`swift`, `iconutil`, `sips`, `hdiutil`)

## Project Layout

- `Package.swift` — Swift Package Manager manifest (`VODKALauncherCore`, `VODKALauncher`, `VODKALauncherCoreTests`)
- `Sources/VODKALauncherCore/` — Runtime discovery, GPTK/CrossOver inspection, command generation, PTY runner, DMG extractor
- `Sources/VODKALauncher/` — SwiftUI views, theme tokens, procedural artwork, and AppKit integrations
- `Tests/VODKALauncherCoreTests/` — Unit tests for inspection, PE arch detection, and CLI argument generation
- `build-app.sh` / `build-dmg.sh` — Release `.app` and `.dmg` packaging scripts

## Development Workflow

1. Fork the repository and create a topic branch from `main`.
2. Run unit tests locally before committing:
   ```zsh
   SDKROOT="$(xcrun --sdk macosx --show-sdk-path)" swift test --disable-sandbox
   ```
3. Build and verify the macOS `.app` bundle:
   ```zsh
   ./build-app.sh
   codesign --verify --deep --strict "build/VODKA Launcher.app"
   ```
4. Open a Pull Request describing the change and the macOS / CrossOver / GPTK setup you tested against.
