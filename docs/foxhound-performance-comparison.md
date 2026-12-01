# Why Foxhound can run faster than our Quality build

This review finds concrete mechanisms that can explain the reported advantage:
more overlap in command preparation, fewer broad dependency waits, avoided
Windows mappings, a different host allocator, and reduced rendering/refresh work.
Their individual FPS contributions have not been measured. No runtime setting,
source implementation, executable or running game was changed for this review.

## Exact comparison

- Our preserved fullscreen Quality: `c793e15fcac49e71cf6931051e470888f248642d`,
  executable SHA256 `9060373B3E6C247744D566B511749D70EAEE3F5B79380C7EECBE863676A6BAE0`.
- Current repaired Foxhound: `72949020a91cf3b940d874f2e1a623ad92364ea5`, based on
  <https://github.com/readmet3xt-lab/foxhound> at
  `7281175102a5c5347380e3fb550962dfe6b73986`. Executable SHA256
  `118D3FEA2C99D27D07972A2C67C85C428C58067973F5BE9DE2DA4AC750CE0C16`.
- Foxhound profile: `foxhound-visual-audio-20261130`; writeback restored, helper
  priority override removed, native 1440p, separate 4K UI, RT/FSR/FG off.
- Quality uses FSR Quality, 1706x960 reconstructed to 2560x1440, with 4K UI.
  Thus resolution, reconstruction and rendering policies differ.
- Main `c4620b48` and Quality have identical GPU-crate source. Their remaining
  source differences are in the output/upscaler, lifecycle and UI-resolution
  paths. This does not make every Main executable or launch preset identical.
- Machine: Ryzen 5 7600, 6 cores/12 threads; RX 7800 XT, 16 GiB VRAM; 32 GiB RAM.
- Evidence and pinned sources/diffs:
  `E:/GTA6-VIctory-Data/reviews/foxhound-performance-compare-20261130`.

The inventory covers both source trees. Detailed inspection targets the hot
submission, copy, mapping, allocator, descriptor and shader paths; it is not an
exhaustive security audit or a validated critical-path profile.

## Important active differences

| Mechanism | Our saved Quality preset | Repaired Foxhound | Why it can help and what remains unknown |
| --- | --- | --- | --- |
| Command translation | Thin recording exists in the source but is off when unset | `THIN=1`, eight translating workers; ordered bake exception | Moves translation off title callers and overlaps independent lists. Six physical cores still serve title, driver and audio; eight workers are not automatically optimal. |
| Grouped preparation | `JOIN_PARTS` unset means maximum one | Maximum eight eligible parts | Shares preparation across compatible parts. The code exists in both; this is a configuration difference, with dependency checks retained. |
| Preparation and sending overlap | One lane does both; no split-sender implementation | `SUBMIT_SPLIT=1`, coupled `OFF_LINE=1` path | Prepares the next submission while the sender records uploads, waits for descriptors and enqueues the previous one. Local log confirms activation. This is the strongest new steady-frame architecture candidate, not a measured saving. |
| Dependencies and fills | `RELAY=1`, `CARD_STEPS=0` | `RELAY=2`, `CARD_STEPS=2` | Waits for overlapping flights instead of every flight; eligible fills/copies stay GPU ordered. Both stages already exist in our source. A saved local excerpt exercises GPU fills, but no buffer copies; no saved-ms attribution. |
| Streamed page mappings | Real host mappings | `SOFT_VIEWS=copies` | Keeps page-mapping-copy views as metadata, serves GPU-side source reads from physical backing, materializes on CPU demand. Avoids many kernel map/unmap calls. This implementation is absent in Quality. |
| Rust allocations/build | Release-optimized `diag` profile with diagnostics; system allocator behind counting wrapper | Release without diagnostics; mimalloc | Changes allocation contention and removes per-allocation accounting. Actual startup log confirms mimalloc. It does not replace the game's allocator or make RAM/VRAM unified. No local allocator A/B yet. |
| Upload staging | Parallel copy helper above 4 MiB, smaller batches serial | 128 KiB packed tasks, parallelization from 256 KiB under its conditions | Changes task size and joins scatter/long-copy work. Our build already parallelizes large copies. Optional write-back/non-temporal upload mode is off here, so its AVX code cannot explain the current result. |
| Texture/pass policy | Higher refresh ceiling, catch-up enabled, waiting reads; no equivalent pass blacklist | 16 ms base/8 ms early ceiling, catch-up off, non-waiting reads, two omitted passes | Defers or removes work and can change fidelity. Budget ceilings are not time actually spent. These policies remain attribution confounders after the writeback repair. |

## Source and runtime cross-checks

Stable line references below apply to the pinned source snapshots, not future
branches. Both sides are retained under `source/quality` and `source/foxhound`.

- `list/thin.rs`: Quality 43-58, Foxhound 43-96 and worker creation at 459.
  Both switches require explicit `1`. Quality's preserved launcher clears
  inherited `VICTORY_*` variables before applying its recorded settings.
- `host.rs`: Quality grouped-preparation default at 3285; Foxhound at 4005.
  Stage-two range-dependent waits are described/selected at Foxhound 3141-3152.
- Foxhound `host.rs:3353-3426`: split sender requires stage-two relay, a real
  copy queue, relay copying and captured upload data. Publication, queue/fence
  order and lock progress are part of the mechanism. `off_line()` is gated by
  this path; toggling split also changes that dependent behavior.
- Foxhound `xmem.rs:2316-2398`: lazy copies are read from backing pages and
  CPU-touched mappings become real through the fault path. Queries, kernel
  writes and alias guards need coordinated handling. The source explicitly
  leaves other unhooked host calls accepting these pointers as a coverage risk.
- Foxhound `heap.rs:1-91`: startup selects mimalloc or `ALLOCATOR=system`
  once; only layer Rust allocations change. Quality `copystat.rs:401-497`
  wraps the system allocator with unconditional allocation counters when
  diagnostics are compiled. Feature forwarding and the saved build command
  confirm that Quality includes this code. Its `diag` profile is optimized,
  not a debug/unoptimized build. Foxhound's optional fat-LTO `dist` profile
  was not used for our executable.
- `host/send.rs`: Foxhound task sizing/packing at 206-323 and dispatch at
  384-435; Quality uses `shadow::copy_all`, which already parallelizes above
  4 MiB. Do not describe our whole copy path as serial.

A bounded 1 MiB excerpt of the existing normal Foxhound log is saved with byte
offsets, timestamps and hash in `runtime-activation.json`. Its window is about
21:30:46-21:31:56 IST; the player's scene and movement were not labelled.
It is activity evidence, not an A/B benchmark:

- The last ten-second mapping report recorded 13,420 metadata-only views,
  9,562 released untouched, zero materialized host views, and 9,341 reported MB
  served from backing pages. These are reported counters, not allocation
  savings, avoided PCIe transfers or a measured frame-time reduction.
- One final per-frame report shows 33.9 submissions prepared with their
  predecessor, while the separate sender is active. Its times overlap the
  preparation lane and must not be added as savings.
- One report counts 12,301 GPU-side fills and zero buffer copies. Eligibility
  and traffic vary by scene; the copy stage is not a universal zero-copy path.
- The excerpt confirms zero skipped declared WC writes. The harmful writeback
  bypass is off in the repaired preset, so it cannot explain a remaining
  advantage of that preset. Earlier broken-preset speed is preserved separately.

Startup lines additionally confirm eight translation workers, split sending,
metadata-only copy views and mimalloc. `runtime-tail.log` is an immutable copy
of the bounded excerpt; the original log path is retained. No new recorder,
benchmark, game restart or setting change was introduced.

## Avoid attributing improvements twice

In-place descriptor synchronization and quick span rejection already default
on in Quality. Quality already includes our descriptor-batching implementation;
Foxhound has its own TableBatch path, whose relative cost is not established
here. The UI/foliage repairs are present in both. Foxhound's heap-round marks
reuse an idea already implemented in
our optional `port_journal` path, though our saved preset leaves that path off.
Different names alone do not establish a better algorithm.

The shader review finds early-depth handling and newer wave/LDS lowering.
Much of the new paired-wave machinery targets console wave64 on 32-lane hosts;
it is not automatically an RX 7800 XT gain. Both sources already understand
host wave/RDNA settings. Early-depth could alter eligible GPU work and visuals,
but no local GPU timing isolates its effect. RT and frame generation are off.

The older fork survey reported an allocator regression/revert at another
snapshot. Preserve that contradiction: the currently pinned source and startup
log explicitly select mimalloc. Neither its source comments about other runs
nor its presence establishes a performance win on this machine.

## What the evidence supports next

The strongest architecture lead is the split submission pipeline; the strongest
streaming lead is metadata-only copy views. Allocator and diagnostic-build
differences are separate, relatively small controls to isolate. Some useful
dependency/copy/recording paths already exist in our base and need no wholesale
port. Our older full guard/combined tests had no credible FPS gain; those
results remain valid and are not overridden by this whole-fork comparison.

Before importing the split path, use a short same-executable on/off control on
Foxhound with the visual repair retained, identical scene/cache and isolated
saves. Document its dependent off-line behavior. This can test a specific
mechanism without importing several architectures at once. Profiler calibration
remains pending before claiming exclusive bottlenecks or recoverable milliseconds.
No comparison or optimization is launched by this review.

For a future port, preserve flight publication, descriptor freshness, alias
coherence, GPU queue ordering and eager fallback. Keep lazy mapping scoped to
`copies` initially; audit CPU faults, query/protection and kernel write paths.
Track committed memory on 32 GiB RAM rather than assuming mimalloc or deferred
views must reduce it. Keep the normal writeback fix. Do not import skipped
passes or stale visibility as a correctness-preserving FPS improvement.

The original 16.64 FPS Foxhound sample had the earlier visual shortcuts and
later reported missing geometry. The writeback-restored short sample was 13.45
reported FPS; our earlier Quality street sample averaged 11.8. These are
different scenes/windows/settings, not a measured +1.65 or +5 FPS gain. Code
review establishes mechanisms and activation; individual causal FPS remains open.
