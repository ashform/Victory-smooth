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
new dynamic table. Consecutive destination slots become ranges in one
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

Status: implementation and tests prepared; offline/native checks, CPU timing
and gameplay comparison are pending. No FPS benefit or memory saving claimed.
