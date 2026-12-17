# Changelog

## [1.2.0] - 2026-12-17

### Added
- Full support for the clean [`DevisArjun/vodka-macos`](https://github.com/DevisArjun/vodka-macos) `v0.7.7` merged port alongside `vodka-macos-expanded` and standard `vodka-macos`.
- **Ray Tracing control (`RayTracingMode`)**: Auto (`<= 18 GiB` Off, `24+ GiB` Hardware), Hardware RT (`--rt hardware`), or Off (`--rt off` / `D3DM_SUPPORT_DXR=0`) to eliminate 16 GB M-series memory starvation.
- **Mip LOD Bias control (`MipBiasMode`)**: `Auto`, `Auto Soft`, or `Off` (`LARP_MIP_BIAS`) to keep road and world textures crisp under MetalFX / FSR upscaling.
- **MVFG Error Fallback toggle**: Disabled by default so Frame Generation stays strict `2x` MetalFX without blurry interpolated MVFG artifacts (`LARP_MVFG_FALLBACK=1` opt-in).
- **RAM-aware presets & 16 GB diagnostic**: Detects host unified memory (`<= 18 GiB`, `19..28 GiB`, `29+ GiB`) in presets (`Smooth 60`, `FSR 4 Balanced`, `Auto Detect`), dials worker threads cleanly (`3/3` on 16 GB), and warns if Hardware RT is forced on 16 GB Macs.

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
