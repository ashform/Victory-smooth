# Foxhound AMD trial, 30 November 2026

User requested an isolated run during profiler repair. This is a complete fork
trial, not an imported optimization or proof of a particular patch. Main and the
Quality executable/settings remain preserved. No optimization may be merged
without a measured blocking mechanism and a testable prediction.

Upstream: https://github.com/readmet3xt-lab/foxhound

Pinned revision: `7281175102a5c5347380e3fb550962dfe6b73986`.
Source: `E:/GTA6-VIctory-Repos/foxhound-20261130`.
Reviewed custom build scripts, dependency changes, startup/configuration paths,
mod discovery, vendor gating, image-cache writes and network/process/file
matches. No suspicious behavior found in inspected paths; this is not a full
security audit or a guarantee about all code. No unsigned release binary or
NVIDIA SDK was downloaded/executed. Built the pinned source with locked
dependencies and the existing E: tools/D: compiler cache.

Executable:
`D:/GTA6-VIctory-Builds/foxhound-7281175102a5-20261130-180520/victory.exe`

SHA256: `39928D8BD1B4802F84D4ADE17CEEAECF00178AA17B419E8BAA00DC3AFC9761D6`.
Release profile, diagnostics off, LTO off, 16 codegen units, loader 20, two build
jobs. This is not the maintainer's fat-LTO dist binary. Import check passed with
zero missing imports. Shader preparation completed successfully.

All trial data/logs/cache/configuration are under
`E:/GTA6-VIctory-Data/experiments/foxhound-20261130`. Forty-six runtime files were
copied from normal Quality and hash-verified; original data is unchanged.
LOCALAPPDATA is redirected to the empty trial directory, including the fork's
automatic mods folder. Backups and executable snapshots retain their D: paths.
Do not return trial saves to Quality while the game is running.

First run: Series X, 2560x1440 output, game FidelityFX Quality path at 1706x960,
AMD wave64/RDNA host, DLSS/FG/RT off. It exited during loading with
`0xc0000094` at title RVA `0x28f03e8`. Its crash log reports:

> FSR_API_DEBUG_ERROR: Shipping FSR4 configuration mismatch

The included upscaler requires maxUpscaleSize 1920x1080 and rejected 2560x1440;
its fixed Quality shader tables do not cover that request. This is a confirmed
configuration failure, not a measured FPS bottleneck or general AMD/FSR limit.
The original profile, crash log and dump are retained in the trial folder.

Retry: `VICTORY_FSR_PATH=0`, native 2560x1440, DLSS/FG/RT off. The first run's
pipeline catalogue is warmed before restarting. This renders more pixels than
our external-SDK Quality build, so its FPS cannot be compared directly. The
upstream bundle also changes several CPU, memory and graphics settings together;
it cannot establish per-patch causality.

The first native run reached gameplay. A 30-second stationary street sample
counted 499 reported frames over 29.981275 seconds: about **16.64 reported FPS**.
This uses the fork's complete reporting windows, not PresentMon or a matched
Quality comparison. Process CPU averaged about 77.97% across 12 logical CPUs;
private committed memory rose from 30.95 to 31.19 GiB during this short window.
Those counters do not identify a frame bottleneck, leak or PCIe saturation.
Evidence: `native-street-result.json` and `street-20261130-182832.jsonl` in the
trial directory.

The user initially reported correct graphics, then estimated about five more
FPS than our build but reported Jason's missing head and disappearing trees.
Both reports are retained. A same-preset restart used the warmed pipeline cache
and a fresh verified save backup. The restart did not receive a head/tree pass:
the next requests were to repair overlapping UI and add our foliage fix.

Direct inspection of the second run's 2560x1440 load menu showed the selected
save row crossing into the preview/title area and description text crossing
the bottom action buttons. This is observed UI corruption, separate from the
reported foliage issue. Native 1440p currently changes the preview viewport;
our accepted separate 4K interface instead preserves the design layout.

An isolated follow-up is on
`E:/GTA6-VIctory-Repos/foxhound-20261130`, branch
`codex/foxhound-amd-graphics-20261130`. It adapts our accepted interface commit
`34874805ba4e28d3af54d53ee6158d6f8b4e13df` and foliage descriptor commit
`d831cd851f94e54415c2294fb2e73a3b04a3e7b8`. Foxhound's list heap still had the
shared-staging-only guard that our foliage patch repairs. Its global raw-twin
setting did not already include this repair. The follow-up has separate saves,
a physical copy of the warm cache, and distinct UI image-cache names. Both
requested correctness fixes have independent switches; testing them together
addresses separate visible symptoms and makes no per-patch FPS claim.
See `E:/GTA6-VIctory-Data/experiments/foxhound-amd-graphics-20261130` for pinned
source/build identities, checks and subsequent visual reports.

The repaired source is `9fedc3feb6b9c0d84d2721f4a49f77dd0e090c27`;
the foliage-only commit is `b13269d68b0585e6c6f9783821fd69927c271131`.
Targeted RX 7800 XT descriptor checks, three real-image display checks and
the optimized build/import check passed. The user then confirmed **menus and
graphics look correct** in the normal running game. This is a short combined
visual pass, without a timed FPS comparison or long stability claim.

Graphics executable:
`D:/GTA6-VIctory-Builds/foxhound-graphics-9fedc3feb6b9-20261130-191022/victory.exe`

SHA256: `A6D40F0B36CBB390E3B80C4FC4FFA4A0946ED8A0DA410C06990850ED255F9839`.

After closing any game normally, run the repaired trial with:

```powershell
powershell -ExecutionPolicy Bypass -File E:/GTA6-VIctory-Data/launchers/Play-Foxhound-Graphics.ps1
```

To rebuild its exact branch, use the experiment's `build.ps1`. To return to
unpatched Foxhound, use `Play-Foxhound-Trial.ps1` in the same launcher folder.
Each launcher verifies the executable and makes a fresh verified backup of its
own trial saves. The repaired trial started with verified copies of the latest
unpatched saves, but later progress stays separate until explicitly returned
with verification. Main/Confirmed/Quality and their original data are preserved.

On the user's FPS-dip question: **our 2 MiB physical-section cap is absent**.
Foxhound's `XMemAllocatePhysicalPages` still creates one backing section for
the entire request; cached section windows are a different mechanism. The local
remapping fix is `69543cd16e92b23feb9f854b684a90c0c3f2dee9`. It is recorded as
a possible separate adaptation, with constants-heap, DirectStorage and lifetime
dependencies to preserve. No Foxhound stall attribution, port or FPS benefit is
established by this static comparison.

Preserved helper:
`E:/GTA6-VIctory-Data/launchers/Play-Foxhound-Trial.ps1`.
Modes Check, Shaders and Warm prepare/validate; Warm uses only `--used`
catalogued pipelines. The initial all-created warm-up was stopped after its
verified offline workers had prepared over 44,000 entries; no game was killed.
Partial caches remain preserved. Launch verifies a fresh backup
and starts only the isolated fork. It never closes a running game.

Track current status in `trial-status.json`, launch identities in
`latest-launch.json`, and the rejected preset in
`profile-fsr-quality-rejected.json`. Return to normal Quality through the
preserved Main FSR 1440p launcher after normal closure and verified save return.

Profiler repair remains outstanding; see `docs/profiler-repair.md`.
