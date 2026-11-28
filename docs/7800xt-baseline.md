# RX 7800 XT development baseline

The preserved working source is commit
`69543cd16e92b23feb9f854b684a90c0c3f2dee9`, tagged
`checkpoint/stable-driving-20261128` in the private repository
`Ashu-14-oct/VIctory-7800XT`. Its history and GPL-3.0-or-later licence are
retained. No game files, saves, screenshots or translated shaders belong
in this repository.

The machine has a Radeon RX 7800 XT 16 GB, Ryzen 5 7600 and 32 GB RAM.
The user reported steady 10-12+ FPS while driving after the small-section
patch. Separate house runs supported fewer remapping stalls; their draw
counts differed, so they did not establish an average FPS increase.
Existing indoor graphical corruption remains unresolved.

## Reproducing the configuration

`scripts/7800xt-settings.json` records the working environment switches:
Series X, native 1920x1080, no frame generation, 2 MiB backing sections
only for physical allocations of at least 1 GiB. It preserves the
constants heap and the existing texture-refresh deferral.

Use the pinned Rust toolchain, MSVC and the title files supplied outside
the checkout. Build outputs, Rust caches, temporary files and runtime
data should go to E: where available. The measured build used:

```powershell
$env:CARGO_INCREMENTAL = '0'
$env:CARGO_PROFILE_DIAG_LTO = 'false'
$env:CARGO_PROFILE_DIAG_CODEGEN_UNITS = '16'
cargo build --locked --profile diag -p victory --features diagnostics
```

The environment map is applied before running the built executable:

```powershell
$settings = Get-Content scripts/7800xt-settings.json -Raw | ConvertFrom-Json
foreach ($setting in $settings.PSObject.Properties) {
    Set-Item -LiteralPath "Env:$($setting.Name)" -Value ([string]$setting.Value)
}
# Also set VICTORY_CACHE_DIR, VICTORY_DATA_DIR and TEMP/TMP outside this
# checkout, and supply the user's own executable to:
# victory.exe run <executable> --console series-x --execute
```

## NVIDIA memory review, 2026-11-28

Source reviewed: `trustno1-coder/VIctory-NVIDIA`, pinned to
`63b902fe1720a5188ee79d94a88c8de0470f6349`.

The experimental `codex/perf-nvidia-memory` branch builds on the exact
stable checkpoint. It ports resource-description and view-description
padding normalization from commits `4eead678` and `144aca0`, including
the conservative multisample handling in `64d4931`. The resource-padding
fix originated in JMAN730/project-flamingo `b1e0cd1d`. Credits are also
kept beside the adapted functions.

Regression tests reproduced duplicate view identities on the old code.
The new tests exercise repeated padding variations, meaningful fields,
buffer and texture views, unknown dimensions, unaligned input and null
descriptions. The existing synthetic address-reuse fixture now clears its
ResourceDesc padding.

The change prevents unused bytes from adding cached view identities.
It does not fold buffer offsets into addresses, discard live ownerless
descriptors, alter texture quality or import NVIDIA SDKs or launchers.
No new game FPS or RAM-saving number has been measured for this branch.

The broader VRAM slot-eviction stack, command-allocator trimming and
packed indirect-budget buffers remain candidates for separate review and
measurement. They affect texture re-creation and GPU resource lifetimes;
they are not enabled or imported by the padding fix.

Keep the stable tag and executable until the new branch has been tested
in the same house and street views and during longer driving sessions.
