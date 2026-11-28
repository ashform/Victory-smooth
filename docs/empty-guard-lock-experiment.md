# Empty guard notification experiment

Branch: `codex/perf-empty-guard-lock-20261129`, based on main
`cd9e78711fd39a1cbb124cb50e1cf56617576725`. The existing main and confirmed
executables, profiles and canonical saves are preserved.

Reference: XEN commit
[`77d7fd4421fae07e4ccf49885f3f0f23be536667`](https://github.com/crossducking/RAZDA4A-XEN/commit/77d7fd4421fae07e4ccf49885f3f0f23be536667).
Only its allocation/write empty-range guard-lock skips are adapted. No SRV
cache, changed upload mode, mip correction, larger in-flight cap or memory-stack
port is included.

`VICTORY_GUARD_EMPTY=1` enables the experiment; unset retains the original path.
Allocations first inspect held blocks under a shared guard and still recheck
nonempty ranges exclusively. Write notifications first inspect the existing
SeqCst `PROTECTED` bitmap, published before page protection. Actual guarded
ranges retain their exclusive recheck/opening and descriptor page notifications
always run. No lock is upgraded while held shared.

Counters report checked/skipped allocation and write notifications per frame.
These show path use, not measured time saved. The normal saved street sample's
approximately 49 ms all-thread guard wait covers other callers and overlaps
worker threads; it is not promised frame-time savings from these two changes.

For Ryzen 5 7600 / RX 7800 XT 16 GiB / 32 GiB RAM, keep Series X native 1440p,
the accepted raw-view/HUD fixes, descriptor batching, light DRED, 2 MiB physical
sections and ordinary 4 MiB mirror windows. No GPU-timing mode is used.

Validation includes the existing watch/alias/mapping tests with the switch off
and on, plus focused regressions for empty notifications finishing under a
shared guard and an unguarded range prefix not hiding a guarded alias tail.
No whole-renderer or long gameplay rerun is necessary for the initial check.

Evidence/tools: `E:/GTA6-VIctory-Data/experiments/empty-guard-20261129`.
Compiler output, larger logs, temporary files, isolated saves and executable
snapshots use D: while E: is nearly full. Status/results and exact source/binary
identities will be recorded there. No gameplay FPS gain is established yet.

## Initial validation and launch

Implementation/build source:
`e2fa42b0f333a484fb841afc9fc63d75a565ce6f`.
The diagnostics watch suite passed with the switch off and on: **55 passed,
zero failed, one existing ignored** in each mode. This includes the new empty
notification progress and guarded-tail alias regressions. Diagnostics Clippy
passed with warnings denied. Checks are under the D: experiment's
`checks/results.json`.

The optimized diagnostics executable passed the standard build helper's import
check, then the isolated profile passed again with the feature enabled: five
modules, zero missing imports. Build SHA-256:
`B081437B7AA691693BDAB7C1C4FFAEF90A6CA22BC6B5B109B8442FC6822E55FF`.
Snapshot:
`D:/GTA6-VIctory-Builds/codex-perf-empty-guard-lock-20261129-e2fa42b0f333-20261129-001717/victory.exe`.

Twenty-seven files were verified across canonical, seed and working save
copies. The enabled test launched at 00:17 IST on 29 November, PID 17384,
Series X / native 1440p, light DRED, descriptor batching on. No timing profiler
or A/B cycling is enabled. A short driving/walking route is requested to check
actual streaming-notification activity and visuals. No paired control or
gameplay FPS benefit is established.

Enabled experiment launcher (close any game normally first):

```powershell
powershell -ExecutionPolicy Bypass -File E:/GTA6-VIctory-Data/experiments/empty-guard-20261129/tools/launch.ps1
```

Main/Confirmed retain the recorded normal behavior. The generic LatestBuild
launcher leaves this opt-in switch off; use the experiment launcher above for
the enabled test. The feature is not merged into main.

## Short driving result and decision

The user reported being in a car with correct graphics. A 60.046-second route
capture collected 12 process samples and 12 renderer frame intervals:
`D:/GTA6-VIctory-Data/experiments/empty-guard-20261129/diagnostics/20261129-001933`.

The bounded log contains **zero empty-guard activity lines**, although the
normal relay logger ran 57 times; the new counter logger is called immediately
after that normal logging and omits entirely zero counts. The feature was
enabled in the launch manifest and had logged a few allocation skips before
capture. Therefore no checked/skipped notification activity was observed in
the sampled intervals. Edge intervals and rounded counters do not establish
that this path can never matter during other streaming/loading workloads.

Renderer interval means averaged 101.317 ms (about 9.87 FPS by its reciprocal).
This was one changing route, without a matching same-build control, so it
establishes neither an FPS improvement nor a regression. Detected errors,
shader errors and counter-error samples were all zero. The user reported no
new graphical problems. Correctness checks and a usable route do not make this
a demonstrated performance improvement.

Decision: keep the feature off in normal presets and retain the experimental
branch/build. Do not run more stationary comparisons without a workload showing
these notification calls. Other guard users still account for aggregate waits;
this patch only avoids locks in two notification paths. Deprioritize this
candidate in the bottleneck index and check actual support/path use for the
bounded ReBAR upload candidate before a new gameplay experiment.

After normal user shutdown, the game's rotated save-version directories were
copied to a staged directory and all 27 files verified. The original canonical
data is retained at:
`E:/GTA6-VIctory-Data/experiments/resolution-1440p/data-before-empty-guard-20261129-002308-606`.
The seed and working test saves remain on D:. Main relaunched at 00:23 IST,
PID 17832, executable `9CCEED71...`, light DRED, no timing mode and no
`VICTORY_GUARD_EMPTY`. Its additional verified latest-save backup is:
`D:/GTA6-VIctory-Backups/saves/20261129-002308-987-Main/data`.

The first restoration attempt stopped before changing any saves because file
sets differed (the game advanced Player/SARC version directories). Verified
whole-directory staging handled that rotation; no old/new save versions were
mixed or deleted. Full inventories are in the experiment's `restoration.json`.
