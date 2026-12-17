# Changelog

## [1.1.0] - 2026-12-17

### Added
- Rockstar Games Launcher–inspired obsidian & amber-gold UI (`Theme.swift`, `HeroArtwork.swift`) with procedural Vice-City sunset backdrop, game library rail, telemetry spec tiles, and gold `V★` app icon.
- One-click performance presets (**Smooth 60**, **FSR 4 Balanced**, **Auto Detect**).
- macOS CI workflow (`.github/workflows/ci.yml`), `CONTRIBUTING.md`, and GitHub issue/PR templates.

### Changed
- Upgraded window chrome to seamless hidden-titlebar layout (`1260×820`) with collapsible dark console drawer.
- Bumped app bundle version to `1.1.0` (`CFBundleVersion` `2`).

## [1.0.0] - 2026-12-17

### Added
- Initial macOS SwiftUI launcher for `vodka-macos` and `vodka-macos-expanded`.
- Auto-discovery and diagnostics for CrossOver / CrossOver Preview, GPTK `4.0b3+`, and `game_scarlett_master.exe`.
- Full Upscaling, FSR / FSR 4 (`--fsr4`), and Frame Generation (`2x`, `3x`/`4x` MVFG) integration.
- Guided GPTK DMG extractor, Wine prefix manager, live PTY console, and `.dmg` packaging.
