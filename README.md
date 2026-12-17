# VODKA Launcher (macOS)

Native macOS SwiftUI launcher for [vodka-macos](https://github.com/mathiash98/vodka-macos) and [vodka-macos-expanded](https://github.com/tyomechka/vodka-macos-expanded).

## Features

- **Rockstar-inspired desktop UI**: Obsidian & amber-gold library rail, procedural Vice-City hero stage, live telemetry tiles, and collapsible dark terminal drawer.
- **Auto-discovery & validation**: Detects local `vodka-macos` / `vodka-macos-expanded` checkouts, `game_scarlett_master.exe` (`1.0.2.1`) and companion DLLs, CrossOver / CrossOver Preview installations, and GPTK (`4.0b3+` `redist/lib`).
- **Compatibility diagnostics**: Flags CrossOver Preview builds missing ARM64 D3DMetal (`CrossArch`), standard-repo `bin/wineloader` mismatches, stale ARM64 `wineprefix-test` prefixes, and Metal 4 / `4.0b3` warnings with one-click fixes.
- **GPTK DMG extractor**: Guided extraction of `redist/lib` from Apple Game Porting Toolkit `.dmg` images (including nested Evaluation Environment DMGs) into `~/.cache/vodka-macos/gptk/`.
- **Upscaling, FSR & Frame Generation**:
  - `LARP_UPSCALER` (`dlss` MetalFX bridge, `fsr`, `xess`, `off`), render scale presets, sharpening (`RCAS` / `CAS`).
  - Frame Generation (`off`, `2x`, plus `3x`/`4x` MVFG on `vodka-macos-expanded`), generator backend, inline HUD blending, and VSync pacing.
  - Native FSR 4 MetalFX hook integration (`--fsr4`, `--fsr4-src`, `FSR4_RCAS`, `FSR4_MODEL`), one-click `pikandchute/fsr4-native-macos` clone, and `fsr4-hook.log` viewer.
- **Live PTY terminal & prefix manager**: Unbuffered output, interactive `[y/N]` input, Wine prefix inspection (`x86_64` vs `arm64`), and `crashes.log` / `stalls.log` tabs.

## Requirements

- Apple Silicon Mac on macOS 14.0+
- Xcode / Command Line Tools (`swift`, `iconutil`, `sips`)

## Build & Run

```zsh
SDKROOT="$(xcrun --sdk macosx --show-sdk-path)" swift test --disable-sandbox
./build-app.sh
open "build/VODKA Launcher.app"
```

To package a distributable `.dmg` installer (`build/VODKA-Launcher-1.1.0-arm64.dmg`):

```zsh
./build-dmg.sh
```

Or download the latest `.dmg` directly from [Releases](https://github.com/DevisArjun/vodka-launcher/releases).

## Contributing

## What's New in v1.2.0

- **Supports the clean [`DevisArjun/vodka-macos`](https://github.com/DevisArjun/vodka-macos) `v0.7.7` merged port** (auto-discovered alongside `~/vodka-macos` and `~/vodka-macos-expanded`).
- **Ray Tracing control (`--rt auto|hardware|off`)**: `Auto` turns RT off (`D3DM_SUPPORT_DXR=0`) on `<= 18 GiB` Apple Silicon Macs to prevent unified-memory texture blur and stuttering, while keeping hardware RT available on `24+ GiB` Macs.
- **Texture Mip LOD Bias (`LARP_MIP_BIAS=auto|auto-soft|off`)**: Sharpens textures while MetalFX / FSR / XeSS upscaling is active.
- **Strict 2x MetalFX Frame Gen**: Disables MVFG error fallback (`LARP_MVFG_FALLBACK=0`) by default to prevent multi-frame interpolation artifacts.
- **RAM-aware presets & 16 GB warning**: Automatically sizes worker threads for `<= 18 GiB`, `19..28 GiB`, and `29+ GiB` Macs, and flags forced Hardware RT on 16 GB machines.

See [CONTRIBUTING.md](CONTRIBUTING.md) for local setup, architecture overview, and pull request guidelines. See [CHANGELOG.md](CHANGELOG.md) for version history.
