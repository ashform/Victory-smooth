# Victory-smooth

An experimental Windows compatibility layer for Xbox Series software, based on
VIctory and its community forks. This fork focuses on consistent frame times,
correct graphics and memory handling on a **Ryzen 5 7600, Radeon RX 7800 XT
(16 GB VRAM), and 32 GB RAM**.

This is compatibility-layer source code. Supply your own game files separately.
Game executables, assets, saves, SDK packages, shader caches and built binaries
are not included in the published Git tree.

## Current work

- AMD memory-mapping and streaming fixes, with preserved CPU/GPU writeback.
- Foliage raw-buffer view fixes and correctly scaled 1440p HUD composition.
- FidelityFX upscaling support and an F3 menu for selecting supported FSR modes.
  Saved menu choices apply after restarting the game.
- CPU scheduling and frame-time diagnostics, with observations kept separate
  from unproven performance claims.

Performance depends heavily on the scene. Low frame rates and intermittent
visual issues remain; **30 FPS is a development goal, not a demonstrated result
on this machine**. RT and frame generation remain experimental. The regular
local playback preset uses Series X, 1440p FSR Quality, RT off and FG off.

The most recent diagnostic observed runnable-worker scheduling delays. A
six-worker preset is prepared for comparison with the eight-worker control;
no six-worker FPS improvement has been measured. Aggregate GPU usage includes
a clock-keeping compute task and cannot establish scene-rendering saturation.
See [profiler findings](docs/profiler-calibration.md).

## Build and run

Use Windows x64, the Rust toolchain pinned in `rust-toolchain.toml`, and MSVC
C++ build tools with the Windows SDK. The graphics backend requires a suitable
Direct3D 12 GPU with Shader Model 6.6 and mesh-shader support.

```powershell
git clone https://github.com/ashform/Victory-smooth.git
cd Victory-smooth
Copy-Item victory.example.toml victory.toml
# Edit victory.toml to point to your own files, data folder and cache folder.
cargo build --locked --release -p victory
.\target\release\victory.exe run 'D:\YourGame\game.exe' --execute --console series-x
```

Keep game data, saves and caches outside the source directory. Their locations
are configurable in `victory.toml`. `CARGO_TARGET_DIR` can put compiler output
on your preferred drive. FidelityFX use also requires the provider described
in the [historical AMD setup notes](docs/README-upstream-amd.md).

The basic command above does not reproduce every tuning switch from the
original test PC. The repository contains its machine-specific experiment and
launcher records; those local paths need adapting on another computer. Use
[scripts/play.ps1](scripts/play.ps1) for the general launcher options, and
[upstream usage documentation](docs/README-fxceless.md) for the CLI.

## Evidence and contributing

[Experiment notes](docs/patch-experiments.json) and
[bottleneck samples](docs/bottleneck-samples.json) record accepted, rejected and
unfinished work. Historical results from different hardware are references;
they are not measurements on the RX 7800 XT. The
[previous AMD README](docs/README-upstream-amd.md) is retained as historical
context, including its original author measurements.

Report the source revision, hardware, settings, scene, symptoms and whether
caches were warmed. Keep game files, credentials and proprietary SDK contents
out of issues and pull requests. Run `cargo xtask policy` before contributing.

## Credits and license

VIctory and the upstream AMD, Foxhound, Metralhas, XEN and other community forks
provided the foundation and reference implementations. Attribution, exact
upstream revisions and adaptation notes are preserved in the Git history and
experiment records. This publication starts from local source revision
`c221901b2973fe78f61952e48f7a81fb3ee5e61d`.

The existing source license is **GPL-3.0-or-later**; see [LICENSE](LICENSE).
The documented BCPack format-table exception is outside that source license;
see the [asset policy](docs/asset-policy.md). This project is not affiliated
with the game's developer or publisher.
