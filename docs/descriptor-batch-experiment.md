# Cached descriptor copy batching

Branch: `codex/perf-descriptor-batch`, from stable main
`08648095c24354a42943afe045f338ab97322647`. Runtime baseline matches the confirmed
E1BFA15A native-1440p tree/HUD build. The previous six-feature bundle remains on
its own branch; none of its performance implementations are a prerequisite.
Its final documentation/ledger is retained for context.

Reference: [VIctory-RDNA commit
4e3a4d2a2c8b47c1c7355d7847def528a506af28](https://github.com/XaviFortes/VIctory-RDNA/commit/4e3a4d2a2c8b47c1c7355d7847def528a506af28),
GPL-3.0. This port takes the CPU descriptor-copy batching idea. It preserves
existing per-slot retained-resource locks, immediate retention, conservative
retirement/fence rules, cached SRV readiness and the accepted raw-twin repair.
Grouped 32-slot locks, SRV memoization, more in-flight work and deferred-release
threads from that fork are excluded from this experiment.

## Behavior and safeguards

`VICTORY_DESCRIPTOR_BATCH=1` queues the cached CPU-only descriptors of each
new dynamic table with at least eight entries. Smaller tables retain immediate
copies. Consecutive destination slots become ranges in one
CopyDescriptors call; nonconsecutive cached sources remain single-descriptor
source ranges. CBV/null/fallback holes are preserved. Main and available raw
twins are copied before table binding. The single-descriptor case uses the
existing CopyDescriptorsSimple call. Absent/zero selects immediate copies.

Scratch is bounded to chunks of 256 cached entries / at most 512 source
descriptors per recording state. A repeated or out-of-order destination flushes
the previous chunk before another write/clear of that row. A scope pins the
thread-local cache to the current recording; nested different recordings use
the ordinary fallback instead of clearing source descriptors still needed by
the outer batch. Thread-local state is restored on unwind; abandoned pending
copies are discarded. Resource references are retained using the existing
per-slot path before publishing the table; displaced references retain the
same retirement rules as the baseline. No shader or allocation policy changes.

The existing sampler heap-sync fixture receives the same allocation/free
notifications as the runtime, as in the earlier combined experiment. This is a
test-only correction for shared watcher/address reuse; the actual sampler-copy
assertions are retained.

## Validation and comparison plan

Pure checks cover destination holes, source order, raw-bank boundaries, nested
recordings, thread isolation and unwind. Native checks execute a synthetic
compute shader through immediate and batched tables containing a CBV hole and
typed SRVs plus the AMD raw twin, comparing actual GPU output. Existing native
unaligned raw-twin checks remain. Run native cases on the RX 7800 XT and WARP.
A native CPU benchmark alternates ordering across three pairs for table sizes
1, 8, 32, 128 and 300, the latter crossing the scratch chunk boundary. It times
CPU descriptor preparation, not GPU execution or game FPS. Tiny-table overhead
may warrant a minimum table size after measurement.

Full renderer checks run with the feature off/on, with the pre-existing
timeline/PDB test exclusion recorded explicitly. Check default/diagnostics
Clippy, asset policy and loader imports. Retain failed first attempts and build
identity in `E:/GTA6-VIctory-Data/experiments/descriptor-batch`.

After those checks, use one isolated gameplay run with
`VICTORY_AB=25,VICTORY_DESCRIPTOR_BATCH`, unchanged native 1440p Series X,
accepted tree/HUD fixes, section/window policies and a warm shader cache. Hold a
repeatable visible street view for about three minutes. Analyze only complete
phases wholly after the user's ready marker, excluding each phase's first
second as the runtime does. Compare frame-weighted frame intervals, draws,
per-phase variation, errors, user visuals and batch activity. New diagnostics
count copied descriptors, actual API calls and destination ranges; fewer calls
do not imply a faster frame. A/B phases share scratch residency, so this is not
a memory-saving experiment. If phase draws differ or a small effect remains,
do not claim an FPS improvement without stronger evidence.

On the Ryzen 7600 / RX 7800 XT / 32 GB system, keep driver/resource safety and
normal six-core recording. Original build, canonical saves, profile and warm
cache remain preserved. Tools/review/evidence stay on E:; compiler output and
temporary files use D: because E: has under 200 MiB free. Save copies can also
use D: to retain enough E: headroom. No tools are installed on C:.

## Offline result and prepared run

Implementation revision: `9ff015f77dbe2be07443794e23a4cf6fbd9c3330`.
Final checks passed 464 renderer tests with the feature off and 464 on (38
ignored, one pre-existing timeline/PDB test filtered), both Clippy configurations
with warnings denied, and the 284-file asset policy. The native shader-output
comparison passed on the RX 7800 XT and WARP; it reads both ends of a 301-slot
mixed table across the 256-entry batching boundary. The AMD unaligned raw-twin
test passed too. No failed first-attempt checks occurred in this port.

Native CPU timing on the final revision, medians of three alternating-order
pairs of 1,000 tables per case:

| Cached entries | Immediate ns/table | Batched ns/table | CPU speed ratio |
| ---: | ---: | ---: | ---: |
| 1 | 177.7 | 186.4 | 0.95x |
| 8 | 1,500.3 | 549.5 | 2.73x |
| 32 | 6,207.3 | 1,954.4 | 3.18x |
| 128 | 24,873.4 | 7,633.8 | 3.26x |
| 300 | 58,278.5 | 17,723.3 | 3.29x |

The one-entry result is worse, so production excludes tables below eight
entries. The original untuned benchmark and final rerun are both retained.
These are CPU-only cache-hit/API timings with common alternating source views
on one thread. Actual table reuse, source distribution, driver contention and
GPU work differ in the game; these ratios do not predict a frame-rate gain.

The diagnostic game executable built successfully, SHA-256
`9CCEED71D11C89064069658E3916B6DEEBCE40C94840D0B6B3EE70F40CCA8029`.
The five-module loader check passed with zero missing imports. The A/B run was
launched at 22:22 IST with PID 2124 from verified isolated save copies on D:,
using the existing warm cache and runtime TEMP there. This keeps the executable,
tools and logs on E: with space left for evidence. Original canonical saves,
confirmed executable and profile remain intact.

## Stationary gameplay result

The user confirmed being on the street and was asked to hold the camera and
character still with the game visible. The 180-second capture began at 22:27
IST. Six complete 25-second phases wholly inside the marked capture were used,
with each phase's first second excluded by the existing runtime logger.

| Mode | Complete phases | Measured frames | Frame-weighted mean | FPS from mean | Mean draws |
| --- | ---: | ---: | ---: | ---: | ---: |
| Immediate copies | 3 | 804 | 89.664 ms | 11.153 | 9,260.16 |
| Batched copies | 3 | 810 | 88.963 ms | 11.241 | 9,242.81 |

The difference is +0.088 FPS (+0.79%) with 0.19% fewer draws in the on phases.
Phase means overlap: 89.0-90.0 ms off and 88.4-89.7 ms on. This establishes
neither a meaningful FPS gain nor a regression. A stationary street sample does
not cover driving, interiors, cutscenes or long-run stability. The user reported
no new graphical problems at the end. The bounded capture contained zero error
matches, zero shader-error matches and zero counter-error samples; existing
dropped-pipeline counters remain and this is not proof of complete rendering.

Activity confirms the optimized path was used. Eleven diagnostic intervals
wholly away from phase boundaries averaged 159,207 affected cached descriptors
in 7,773 host API calls per frame, about 20.5 descriptors per call. Other kinds
of descriptor creation/copying are not counted by this new line. Fewer API calls
do not directly predict a lower frame time.

Separate diagnostic windows away from phase boundaries reported 229.55 ms off
versus 217.12 ms on summed across recording threads (10/11 windows). Submit
preparation intervals were about 48.72/48.31 ms; snapshot and relay-copy-back
work remained. These are interval means with overlap/all-thread accounting,
not exclusive time saved from the frame's critical path. The primary comparison
above uses frame-weighted phase summaries, not these diagnostic-window means.
Batching reduces one class of CPU work; this sample does not identify the
exclusive remaining bottleneck. GPU pass timings and stage dependencies are
more useful next measurements before choosing another larger change.

Both A/B modes retain the bounded scratch and helper scaffolding. No RAM/VRAM
saving was measured, and this same-binary comparison does not measure dormant
code overhead against the original executable. Traffic, world time, animation
and work crossing phase boundaries can affect a small difference. Per-phase
median/p90 values are retained separately and are not pooled frame percentiles.

Evidence: `comparison.json`, `prepare-work.json`, `result.json`, ready/close
user reports and the raw capture under
`E:/GTA6-VIctory-Data/experiments/descriptor-batch`. At the end of testing the
branch was kept optional, off by default and separate from main. Native
correctness and CPU API savings are useful results; gameplay FPS benefit remains
unconfirmed. The later main promotion is recorded below.

## Restoration

The user closed the test normally and requested restoration. The confirmed
E1BFA15A native-1440p tree/HUD executable was relaunched at 22:31 IST with PID
23160, without comparison flags. Latest test saves (27 files) were verified and
carried over; canonical originals were retained at
`E:/GTA6-VIctory-Data/experiments/resolution-1440p/data-before-descriptor-batch-20261128-223143-052`.
The D: seed and isolated test saves, both executables and original E: cache
remain preserved. `restoration.json` retains the original/carried inventories
and profile/launch backups. Cache/TEMP remain on D: while E: is nearly full;
graphics settings and the confirmed executable are unchanged.

## Main promotion and desktop guide

The user subsequently requested merging the tested patch without extending
driving/interior testing. Main merge
`e659d7aec69be1dd05f4aeee558de7475b8060de` has exactly the tested runtime code.
The prior main `08648095c24354a42943afe045f338ab97322647` is preserved as
`codex/backup-main-before-descriptor-merge-20261128`.

The code retains its opt-in switch. The new local Main launcher enables
batching continuously, with no A/B cycling. Confirmed selects the unchanged
E1BFA15A executable. Merging records the CPU-efficiency work, not a confirmed FPS
gain or broader play validation. The running game is not restarted by this
promotion.

`docs/project-state.json`, `scripts/Update-Project-Guide.ps1` and AGENTS.md keep
the user's desktop guide, exact rollback points and simple run/build commands
current. Launcher helpers are also preserved outside the checkout on E: so
rolling source back cannot remove access to the confirmed executable. New
launches verify a save backup on D: before execution. New manual builds retain
their own binary/hash/commit manifest and pass an import-only check before
becoming LatestBuild; no game assets are copied into the source tree.
