# Foxhound mechanisms on our Quality base

This port started on `codex/port-foxhound-performance-20261130` from Quality
`c793e15fcac49e71cf6931051e470888f248642d`. It was merged into Main at the user's
request on 2026-12-01, merge commit `a3477b33cdb79fb4223e9c6a12fb854959e3fe94`.
Source reference: [Foxhound](https://github.com/readmet3xt-lab/foxhound) at
`7281175102a5c5347380e3fb550962dfe6b73986`. The repaired foreign executable is
from `72949020a91cf3b940d874f2e1a623ad92364ea5`; it remains preserved separately.

## Main after promotion

Main uses the Conservative 1440p FSR Quality policy: original texture waiting,
catch-up and refresh budget, with the new memory/scheduling/allocator/upload
stack. The aggressive Ported texture policy remains an explicit experiment.
Balanced and 1080p support are available, with their earlier evidence limits.

`Play VIctory Main.cmd` selects the new Main release build and a verified copy
of the latest trial saves. Main's profile and data are under
`E:/GTA6-VIctory-Data/main/foxhound-20261201`. Confirmed keeps its original
executable, native 1440p settings and legacy save folder. None of the original
data folders or executable snapshots were replaced. New Main progress remains
in its own data folder; carry it through a verified copy when reverting presets.

Source rollback before this merge:
`codex/backup-main-before-foxhound-merge-20261201` at
`c4620b48b75e4e5f288837a6896534c956f68b11`. Executable/profile/save identities and
backups are recorded under
`E:/GTA6-VIctory-Data/reviews/main-foxhound-merge-20261201`.

The generic `Build-Local.ps1` now defaults to the non-diagnostic release profile
used by the working port and retains `-Profile Diagnostics` for investigations.
It keeps tools on E:, the warmed compiler cache and snapshots on D:, preserves
symbols, checks imports and publishes `LatestBuild`. Build the selected committed
branch with the desktop build helper, then use `Play VIctory Latest Build.cmd`.
The Main button remains pinned to the recorded Main executable.

## What was adapted

* Rust allocations use mimalloc, with `VICTORY_ALLOCATOR=system` as a launch-time
  control. Diagnostic builds retain their allocation counters around the same
  selected allocator. This changes our Rust heap, not the game's allocator or
  the driver's allocations. The new release build omits intrusive diagnostics.
* Upload copies can use packed 128 KiB tasks from a 256 KiB threshold under the
  upstream conditions. Our old copy path remains available with
  `VICTORY_PACKED_UPLOADS=0`. It already parallelizes sufficiently large copies.
* Submission preparation can publish immutable upload snapshots and owned D3D12
  command-list references to a FIFO sender. Descriptor rounds and dependent GPU
  fills remain ordered. The split requires the real copy queue and owned staging;
  it falls back when the old optional upload queue is enabled. Production
  borrowed present lists retain their original sender path.
* Parallel Thin recording gains the ordered bake exception. Grouped preparation,
  stage-two GPU fills and range-dependent relay waits are enabled together in the
  new preset. Our synchronous FSR adapter waits for recording completion before
  borrowing its result; it was not replaced by the fork's different FSR API.
* Copied physical-page views can remain metadata until CPU access needs a real
  Windows mapping. HLE mapping/query/protection and GPU read, sparse read, guard,
  texture and fault paths were adapted together. Only copied views use this
  policy. CPU access still materializes mappings; alias writes remain visible.

The sender and its deferred slots depend on owned staging and descriptor
coordination. Soft views require both HLE and GPU hooks. Those pieces are one
correctness unit, rather than independent toggles to cherry-pick blindly. The
user requested a combined port; individual gameplay attribution remains future
work if the bundle is useful.

Our writeback behavior, 2 MiB section cap, raw twins/foliage repair, HUD sizing,
FSR Quality output and audio implementation are retained. No shader blacklist,
WC writeback suppression, global helper priority promotion, RT or FG was added.

## Presets and this PC

All presets use Series X, fullscreen 2560x1440 output, FSR Quality, separate 4K
HUD, RT off and FG off. They use the same new executable and independent saves.

| Preset | Purpose |
| --- | --- |
| Ported | New core stack plus a 16 ms texture ceiling per pass, catch-up off and non-waiting texture reads. These existing policies may defer visible detail. The fork's shared-frame 8 ms cap and larger texture scheduler were not imported. |
| Conservative | Same core stack with our original Quality texture policy. Use if Ported shows late/soft texture detail. |
| Control | Original recording/relay/texture policy, real copied views, System allocator and old upload packing. The executable is still the new release build, so it does not isolate build-feature differences from the old diagnostic executable. |

Ported produced a user report of flashing/incorrect surfaces. A bounded log
review found delayed textures, dropped draws and a null texture-write view, but
did not prove which caused the visible problem. The launcher now defaults to
Conservative, which restores the original texture policy and retains the new
memory/scheduling stack. The user subsequently reports good visuals and roughly
2 FPS more than the original build. That is a short visual pass and user estimate,
not a matched performance benchmark or proof of every scene. Ported remains an
explicit `-Preset Ported` experiment.

The Ryzen 5 7600 has six physical cores and twelve threads. Eight eligible
recording workers mirror the reference, but their scheduling and audio impact
must be observed locally. No global helper priority promotion is applied. On the
7800 XT/32 GiB machine, keeping mapping/transfer correctness and memory headroom
matters more than copying another GPU's claimed FPS or memory figures.

## Validation and limits

The implementation passed release and diagnostics checks, 98 targeted native
checks, and release Clippy with warnings denied. Two separate native D3D12 cases
checked mixed CPU/GPU writes, dependent copies and deferred fills against exact
bytes: all 48 copies ran on the card in each case; the published case also
verified all 24 submissions reached the FIFO sender. Synthetic correctness and
worker counters do not establish gameplay speed or long-session stability.

The final build/import/gameplay status and executable SHA are recorded in
`docs/project-state.json` and the external `build.json`/`result.json`. Do not
describe this port as an FPS gain until the actual gameplay result supports it.

An initial compile caught upstream/older-base interface differences: our
`writes` API, duplicate imported test modules, deferred-slot propagation and the
FSR recorder completion protocol. These were adapted and rechecked. An early
Clippy pass found four small cleanup warnings; the final warnings-denied pass
is clean. The native test explicitly verifies copy/sender activity, preventing a
missing-device early return from being counted as a hardware pass.

## Build, play and recover

The E: launchers survive a source rollback. Close the game normally first.

```powershell
# Build this branch from committed source. Tools remain on E:; the warmed compiler cache stays on D:.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File E:/GTA6-VIctory-Data/launchers/Build-Quality-Foxhound-Stack.ps1
# Start Conservative (original texture policy). A verified save backup is made before launch.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File E:/GTA6-VIctory-Data/launchers/Play-Quality-Foxhound-Stack.ps1
# Explicitly select the same original texture policy:
powershell.exe -NoProfile -ExecutionPolicy Bypass -File E:/GTA6-VIctory-Data/launchers/Play-Quality-Foxhound-Stack.ps1 -Preset Conservative
```

The new executable translates and runs the Xbox title; it does not contain the
game's assets. The launcher selects the game file, render settings and isolated
saves, then records the build identity and logs. First image preparation uses a
fresh namespace. Compatible shader/pipeline caches link to the warmed Quality
cache; original image caches and saves are untouched.

Evidence root:
`E:/GTA6-VIctory-Data/experiments/quality-foxhound-stack-20261130`.
Preservation manifest: `preservation.json`; profiles: `profiles/`; logs:
`runtime/`. Before-port saves were hash-verified under
`D:/GTA6-VIctory-Backups/saves/20261130-215322-956604-BeforeQualityFoxhoundPort`.

Rollback needs no rebuild: close this game normally and use the preserved Quality
launcher at
`E:/GTA6-VIctory-Data/experiments/quality-1440p-fullscreen-20261129/launch.ps1`,
or `E:/GTA6-VIctory-Data/launchers/Play-Foxhound-Visual-Audio.ps1` for the repaired
foreign candidate. Their exact source commits and executable hashes are retained
in `preservation.json`. Trial progress remains separate until explicitly copied
and verified; never overwrite the original saves to switch builds.

## Separate 1440p Balanced trial

`codex/quality-foxhound-balanced-1440p-20261130` enables the existing Balanced
selector for 1440p output. The focused display checks include its mode, scale,
separate image-cache namespace, 4K HUD and preservation of original display calls
against the local game image. Expected scene size is 1505x847 reconstructed to
2560x1440. The working Conservative texture and memory/scheduling policies stay
the same; RT and FG stay off. Actual gameplay quality and speed need observation.

The working Quality executable remains `bc948f9b`, SHA256
`491CF49D03E4CED78A3AF9A2560196485077E5DC7C2F55949E776C40A81BF96A`.
Its source/helper checkpoint is
`codex/checkpoint-quality-foxhound-conservative-20261130` at `448a3bb8`.
Balanced uses its own executable, profile and verified save copy under
`E:/GTA6-VIctory-Data/experiments/quality-foxhound-balanced-1440p-20261130`.

After a normal close, use the preserved `Play-Quality-Foxhound-Balanced.ps1`
launcher for this trial or `Play-Quality-Foxhound-Stack.ps1` for working Quality.
Both are in `E:/GTA6-VIctory-Data/launchers`. The separate Balanced build helper is
`Build-Quality-Foxhound-Balanced.ps1`; it requires the Balanced branch and reuses
the warmed D: compiler cache.

## Separate 1080p Quality trial

`codex/quality-foxhound-fsr1080p-20261201` adds FSR Quality at 1920x1080 output,
with an expected 1280x720 scene and the existing 4K interface plane. It retains
Series X, the working Conservative texture policy, memory/scheduling stack and
fullscreen window. RT and FG remain off. Both 1440p executables and their data
remain preserved; this trial has separate saves and an image-cache namespace.

The focused actual-image checks cover the 82 MiB display pool, packed 1080p
scene size, doubled HUD dimensions, untouched display-call tail, renderer 7,
Quality mode 1 and 1280x720 scale. Other 1080p FSR modes remain disabled pending
validation. Pixel-work reduction does not establish a gameplay FPS gain.

Preserved helpers are `Build-Quality-Foxhound-1080p.ps1` and
`Play-Quality-Foxhound-1080p.ps1` under `E:/GTA6-VIctory-Data/launchers`. Evidence,
profile and isolated data are under
`E:/GTA6-VIctory-Data/experiments/quality-foxhound-fsr1080p-20261201`.
