# Exact-scope buffer copy cost gate

Original local diagnostic, branch `codex/diagnostic-copy-cost-20261129`,
based on Main `47da0a63d1aea9daaa015b4deace4937d1e806a0`.
The six existing Quality/FSR/HUD files from the preserved play runtime
`c793e15fcac49e71cf6931051e470888f248642d` are restored on this isolated branch,
so the test retains that exact display/upscaler path. Apart from the three GPU
hooks and new diagnostic module, runtime source matches the selected Quality
build. These settings belong together to keep the baseline constant; this is
not a second experimental feature or a Main merge.
This implements priority 1 of the [team review](team-copy-architecture-review.md).
No external runtime code or new dependency is imported.

The earlier census found 63.151 MiB/frame of ordinary buffer-copy requests and
1.213 MiB/frame of sampled repeated contents. It did not establish that the
destination was current, that these copies cost much, or that they caused the
frame's delay. This probe measures their cost before adding another comparison.

## Scope and unchanged behavior

`VICTORY_COPY_COST=1` enables fixed numeric counters and clocks only. There is
no hashing, new payload read, copy elision, GPU allocation, retained resource,
per-copy log or hot-path map/lock. The current Quality executable and launcher
remain preserved. This separate diagnostic uses isolated, verified save copies.

The four explicitly committed write-back shared-buffer construction paths are
tagged exactly as in census `b3dd75a35da06f28301ad1493dc905c26c96f343`.
Ordinary `Shadow::copy` excludes mapped VRAM, in-place memory, upcheck splitting,
zero-length requests and copy-mode bypass. The report is installed on the actual
copy worker; it never relies on TLS crossing a thread pool. Its RAII token cannot
be sent to another thread, and nested scopes restore the previous report.

All original reads, zero-filling fallback, `changed`, `card_changed`, snapshots,
sends, CPU publication and synchronization remain in place. Failed initial reads
can partially write before sparse fallback; fallback requested bytes do not
mean that all bytes were successfully read. Holes still become zeros.

## Distinct measurement groups

| Group | Meaning |
| --- | --- |
| `ordinary_copy` | One scoped read plus subsequent changed/card bookkeeping, inclusive worker duration. |
| `read_call` | Existing copy_mapped call, including its original diagnostic bookkeeping and probe boundary/TLS overhead. |
| `bulk_safe_ok/failed`, `bulk_rpm_ok/failed` | Reused existing initial-read clock and actual default safecopy or explicit RPM route/outcome. |
| `fallback` | Reused original sparse-read clock after initial failure; no whole-success claim. |
| `changed`, `card_changed` | Sequential dirty/snapshot bookkeeping portions of the ordinary copy. |
| `unexpected_read` | Ordinary scope did not observe exactly one initial read; its outcome must not be silently classified. |
| `watch_lookup` | Local watch::writes duration, including fast paths the broad WatchUs counter does not count. |
| `run_plan` | Copied/ranged locking, stale-page planning and parts selection before take_all. |
| `take_all` | One invocation's synchronous scheduling/completion latency, including special paths. Invocations may overlap. |
| `ranged_update` | Post-take range metadata publication while copied lock is still held. |
| `nothing_new`, `free_refresh` | Eligible-WB preparation, including no-copy or special-path work; broader than ordinary_copy. |
| `shared_ahead` | Shared batch write-watch preparation, not allocated by census bytes. |
| `mixed_front`, `buffer_flush` | Outer batch elapsed latency. Front batches can include textures/non-WB buffers and scheduling. |
| `publish` | Partial aggregation overhead: publishing numeric records and restoring TLS. It excludes its own record update, clock setup, boundary reads and log formatting. |

Nanoseconds accumulate before display conversion. Each periodic record contains
raw calls, ns, requested logical bytes, maximum invocation latency and five
**disjoint** latency buckets: 0-10 us, >10-100 us, >100-1000 us, >1-10 ms, >10 ms.
Thirty-two aligned atomic banks avoid a shared counter line on every worker.
Maxima reduce by maximum, not sum. Atomic swaps are independent, so an event can
straddle interval boundaries. Analyze sustained-window totals, reconcile ordinary
calls with initial outcomes, and report any unexpected reads or boundary skew.

The scopes nest and overlap. Worker sums are not exclusive frame time, and mixed
batch latency cannot be attributed entirely to ordinary copies. Histograms are
per invocation, not frame percentiles. Do not add these columns as FPS savings,
subtract partial observer time as if it covered all overhead, or compare an
intrusive diagnostic FPS with normal gameplay as an optimization result.

## Validation and capture plan

Focused checks cover bucket edges/max reduction, nested TLS isolation, actual
successful copying, and failed-source zero filling/fallback. Run them with the
probe enabled and disabled. Also check application Clippy, compilation without
diagnostics, a fresh diagnostic build, and the existing game import check.
No broad GPU benchmark or long driving A/B is needed for metadata-only observation.

Four focused tests passed with the probe enabled and disabled; application
Clippy and non-diagnostic GPU compilation passed. An initial frame-denominator
type mismatch was corrected before validation. The challenger also required
disjoint histogram names, a non-Send TLS token and explicit unexpected-read
reporting; those checks are incorporated. The final Quality app is checked again
after restoring its pinned files, before building/import validation.

On this Ryzen 5 7600 / RX 7800 XT 16 GiB / 32 GiB RAM machine, use one short
confirmed balcony scene, Quality fullscreen 1440p with the existing separate HUD,
RT/FG/census/fusion/GPU serial timing off. Analyze after loading settles, with
the same frame denominator in every stage. Record graphics confirmation.

If scoped copying is small, stop the destination-comparison plan and prioritize
watch/planning or command-object reuse. If it is material and the batch latencies
are relevant, proceed only to bounded current-destination observation, retaining
all original operations. Neither result alone establishes removable frame time.

Evidence, build/launch/capture helpers and isolated saves:
`E:/GTA6-VIctory-Data/experiments/copy-cost-20261129`.
Backups and warmed compiler/build/TEMP remain on D:, tools on E:.
After capture, request a normal game exit before carrying over verified latest
saves and restoring Quality. Never force-close the game to switch presets.

## First balcony result

Runtime `8b7b5cf59402b8e2e25cedcad8eca2086e0fb5e5`, executable SHA256
`CA367E080D51B94058086D5B24382CD82DFE37827DFAD1E31F3F1252C1CAC19B`.
The 60.882-second capture started at 19:43:37 IST. Ten complete report blocks
emitted at 10.926-58.420 seconds supply 599 counted frames. Blocks contain work
from the preceding reporting intervals: this is a report-boundary selection,
not exactly 50 seconds of work, and `599/50` is not an FPS measurement.

| Scoped observation | Per counted frame |
| --- | ---: |
| Ordinary WB copy requests | 1,269.91 calls; 61.261 MiB |
| Ordinary copies including bookkeeping | 10.150 ms summed invocation time |
| Successful initial fault-safe reads | 9.711 ms; 59.660 MiB requested |
| Failed initial reads | 0.023 ms; 1.602 MiB requested |
| Original sparse fallback | 0.141 ms |
| Changed/card-changed bookkeeping | 0.048 / 0.075 ms |
| Eligible-WB watch lookups | 25.672 ms; 900.14 calls |
| Eligible-WB nothing-new checks | 6.184 ms; 6,578.91 calls |
| Stale-run planning | 1.209 ms |
| Buffer flush invocations | 13.346 ms summed elapsed latency |
| Partial probe publication overhead | 0.608 ms |

These rows overlap. Watch/nothing-new logical range sizes are coverage requested,
not bytes physically read. The longest scoped copy invocation was 5.242 ms and
the longest flush 11.103 ms; neither establishes a frame-time percentile or
critical-path contribution. There were 760,678 ordinary calls and exactly as
many classified initial reads, zero unexpected reads and zero histogram skew.
Every classified initial read used safecopy; none used RPM. The copy-time
partition reconciles mechanically and does not calibrate observer overhead.

The user replied "im here" to the balcony readiness question; the assistant
requested stillness/visibility. Graphics were not explicitly reconfirmed in
that readiness reply. After capture the user reported no new graphical problems.
The recorder's initial template over-specified the confirmation; original labels
are retained as `*.initial-labels`, with corrected metadata beside them.

The cost gate confirms substantial scoped copying work, but watch lookup work
is the stronger next diagnostic lead. Split its routes, scans, lock waits,
kernel/guard calls and journal materialization before designing a cache. In
particular, final flush already uses ask-ahead batching; the before-write
`refresh_ahead` path does not. Only if that path's queries dominate should a
bounded per-wave batching adaptation be considered. Preserve CPU writes, aliases,
GPU/CPU publication, mapping invalidation and existing batch lifecycle. No generic
cross-step memo or repeated no-gain refresh-cache experiment is approved.

Destination comparison remains a second candidate because copying is material;
the earlier 34.689% sampled equality cannot be multiplied by this timing. There
is no measured avoidable-byte count, confirmed exclusive bottleneck, memory
saving or FPS gain. Dirty bookkeeping and sparse fallback are low-priority here.

The user closed the diagnostic normally. Quality was restored at 19:46:24 IST;
all 28 latest isolated save files were backed up, copied back and hash-verified.
Backup: `D:/GTA6-VIctory-Backups/saves/return-from-copy-cost-20261129-194623`.
Capture: `E:/GTA6-VIctory-Data/experiments/copy-cost-20261129/runtime/diagnostics/20261129-194337`.
Raw counters, accepted report blocks and accounting checks are in
`cost-summary.json`; conclusions and recovery identity are in `result.json`.
