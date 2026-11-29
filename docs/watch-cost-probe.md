# WB memory-check routes and phases

Original local diagnostic on `codex/diagnostic-watch-cost-20261129`, based on
Main documentation `de4fc09f84e53ebf89d09d4398c9270fd5981d9e` and the preserved
Quality/copy-cost runtime `8b7b5cf59402b8e2e25cedcad8eca2086e0fb5e5`.
No external runtime code, SDK or dependency is imported.

The [previous cost gate](copy-cost-probe.md) measured 25.672 ms/frame of
eligible-WB watch lookups versus 10.150 ms/frame of ordinary copies. These are
summed invocation durations, including waits and overlapping work. They identify
a useful investigation target, not an exclusive bottleneck or removable FPS cost.

## Observation contract

`VICTORY_WATCH_COST=1` activates a numeric scope immediately around the original
`watch::writes` call in eligible shared write-back Shadow refreshes. It ends
after the function returns and its query/journal/part guards have been released.
No memory payload is sampled. No query, predicate, reset, note, guard, dirty mark,
copy or publication is repeated, skipped or reordered for the probe.

The previous `VICTORY_COPY_COST=1` counters are enabled as a simultaneous scope
denominator, not as a second optimization. Their watch-lookup duration now also
includes the new diagnostic's publication overhead. Do not compare their value
against the earlier run as a performance improvement/regression test.

Context is set on the actual executing unit for before-write refreshes, front
refreshes and final flushes, including serial and non-light paths. Uncovered
callers remain Unknown. Pool jobs do not inherit a submitting thread's TLS.
Nested contexts/reports restore their parent, and tokens cannot cross threads.

Each call is classified once by its terminal path: initial/after-wait journal
hit, published/fresh journal answer, successful kernel/guard/retry-kernel producer
with empty/nonempty new pages, or an explicit unavailable path. Unknown and
duplicate route classification remain visible. **Producer-empty does not imply
an empty returned journal vector**; that vector can contain older page notes.

Local phase clocks cover existing journal/part acquisition, overlapping-range
acquisition and waits, ahead/published/view scans, Windows query, reset handling,
query-result packing, guard-helper work, note extraction, note updates and
publication. Acquisition includes local work as well as contention. Note
extraction can acquire shard locks; parent/child timings overlap.

The existing guard timer also includes clearing a view classification and a
retry kernel query. The new guard-helper timer isolates the actual guard call;
the terminal route records whichever producer succeeded. Kernel API timing
reuses its existing clock. No probe flushes global counters while watch locks
are held: inner events accumulate bounded numeric metadata in the local report.

Fixed counters use 32 aligned banks, roughly 195 KiB of static numeric storage.
Only nonzero rows are logged periodically, with raw context, kind, name, frame
denominator, calls, ns, items, requested bytes and maximum invocation duration.
Route items mean returned 64 KiB journal-note entries. Kernel-total items mean
requested 4 KiB pages; successful kernel-API items mean returned 4 KiB entries.
Notes-range items mean entries materialized. They are distinct units and do not
measure physical memory traffic. Phase bytes are zero; route/call bytes are
logical requested WB spans.

Scope totals/routes and nested phase totals must not be added as frame savings.
Maximums are per invocation, not frame percentiles. Independent atomic swaps
can split an event across reporting intervals. Partial publication overhead
excludes timer setup, local TLS updates, its own record and log formatting.
An intrusive one-scene diagnostic does not establish an FPS gain.

## Hypotheses and gates

Final flush already applies filtered `ask_ahead` and matches it with
`ask_ahead_done`. The before-write `refresh_ahead` path currently dispatches
its due list without that batching. This is a conditional candidate, not proof
of duplicated query work. Only consider bounded per-wave batching if that
context's kernel queries dominate, preserving existing view filters, standing
query lifetime, overlapping reset rules and the current step boundary.

If guard work dominates, inspect protection/claim contention. If journal
materialization dominates, inspect its bounded metadata output and lock lifetime.
If acquisition dominates, distinguish waiting from scanning before changing
synchronization. No cross-step answer cache, relaxed invalidation, lazy CPU
publication or repeat of unchanged no-gain refresh memo tests is approved.

Use one short balcony sample with preserved Quality fullscreen 1440p, RT/FG,
census, fusion and serial GPU timing off. Preserve the normal executable/preset;
all 28 latest saves were backed up and independently hash-verified before
preparation. Tools/evidence stay on E:, warmed compiler/build/cache/TEMP on D:.
After the diagnostic, wait for normal game exit before restoring verified latest
saves and Quality. No forced exit to switch presets.

Evidence/helpers/isolated saves:
`E:/GTA6-VIctory-Data/experiments/watch-cost-20261129`.
Gameplay, build and validation results are recorded there as they become available.

Five focused tests passed with the probe enabled and disabled, including a native
write-watched allocation that reports KernelWritten followed by KernelEmpty while
historical journal notes remain present. Two range-extraction checks and the
existing native multiple-asker dirty-page test passed. The optional CPU
microbenchmark stayed ignored. Application Clippy and compilation without
diagnostics passed. The independent challenger found no correctness blocker;
its timing/lock-lifetime limitations above remain part of the interpretation.

## Confirmed balcony result

Runtime `dab263bf56fa8403cafc17aedde2402be5dcc10b`, executable SHA256
`8FA6DED1F647292A95C388D054A3344CFEF6EFE1670742A2423EA7FDD6D7EB86`.
The 60.957-second capture started at 20:07:32 IST. Eight complete blocks with
their preceding report boundary after ten seconds supply 452 counted frames;
the selected boundaries are 10.318-51.929 seconds. No FPS is inferred from this
frame count/window. The user explicitly confirmed balcony, stillness and correct
graphics before capture, and no new graphical problems afterward. Zero ERROR
lines were observed in the bounded renderer slice.

| Observation | Summed elapsed work per counted frame |
| --- | ---: |
| Final-flush watch calls | 15.749 ms; 744.97 calls |
| Final-flush guard-written terminal route | 15.031 ms; 183.69 calls |
| Guard helper, within those calls | 11.077 ms |
| Central contended guard acquisitions | 9.260 ms |
| Timed guard-acquisition wrappers | 6.640 ms |
| Publication, including its synchronization | 2.832 ms |
| Kernel API calls | 0.014 ms; 2.62 failed calls, zero successes |
| Before-write watch calls | 0.190 ms; 119.44 calls |
| Unclassified execution context | 0.134 ms; 97.84 calls |

The rows nest and must not be added. Before-write calls all used ahead/published
answers and issued no kernel queries. **Reject the missing before-write kernel
batching hypothesis for this workload.** Journal extraction and metadata scans
were small relative to the guarded-view path. This identifies a target within
WB flush lookups, not a whole-frame bottleneck or recoverable time.

GuardWait exceeds GuardAcquire because they cover different populations:
`guards()/guards_shared()` report all contended acquisitions, whereas the timed
wrappers report only their callers. In particular, `publish()` acquires the raw
central guard lock. Its wait contributes to GuardWait and Publish without
contributing to GuardAcquire. Waits include scheduling effects; the sample does
not identify every lock holder. Publication's 2.832 ms is not pure bit-setting.

Call/route counts reconciled exactly for before-write and Unknown contexts.
Flush had 336,725 Call records and 336,729 route records, a four-record boundary
skew, with zero route violations or Unknown terminal routes. Unknown execution
context remains explicit; it is cheap here and is not relabelled by inference.
Front context had no scoped calls. These are intrusive measurements and cannot
be compared with the earlier 25.672 ms as an improvement.

## Earlier guard trial recovered and next candidate

An older full `VICTORY_PORT_GUARD` trial was preserved outside the catalog at
`E:/GTA6-VIctory-Data/experiments/guard-locks/{evaluation.json,ab-result.json}`.
Source `8bc12633d016355a645f12692ac1e6637f79eefc`, branch
`codex/reviewed-parent-prs`, November 27. The comparable fixed-balcony pair was
98.0 ms off versus 97.5 ms on, with no credible gain. The four-phase aggregate
97.45 versus 100.93 ms was confounded by a 12.9% draw-count difference. It was
not promoted. The trial included the port's parallel preparation path and was
Series X 1080p. The original evaluation is retained and indexed; absence from
the former catalog was not evidence that it had never been tested.

The new runtime's port-6 guard switch is verified off: no profile or A/B override,
and the pinned implementation defaults off. Do not repeat the broad toggle.

A narrower, **unimplemented** candidate is to independently select the existing
shared guard-lock plus ordered per-block Claims branch in `publish()`, while
leaving guard/protection/fault paths, parallel planning and hot-rest behavior
unchanged. Publication reads clean/held state and changes atomic publication
bits; legacy state mutators still acquire the guard lock exclusively. Keep the
existing Claims and BESIDE recheck so mixed/shared modes do not acquire a new
race. This differs from enabling all of port 6 or caching a watch answer.

The measured region is 183.69 publications/2.832 ms of worker elapsed time per
frame, including contention. Benefit and critical-path effect remain unproved.
Before testing that patch, verify alias/fault/remap/kernel-write handling, claim
ordering, publish-after-write clearing, mixed modes and unchanged conservative
fallback. Use a default-off independent switch, preserve the full port's branch,
and one relevant short comparison only after changed-path native checks pass.
Do not relax tracking or claim the older no-gain trial validates this subset.
Claims currently allocate a small Vec per claimed page; allocation/spin work
could replace the removed queue pressure. Legacy exclusive writers can still
delay shared publishers, and additional shared readers may delay writers. Keep
the existing mechanism intact in the first isolated prototype and reject it if
correctness, writer/fault progress or normal whole-frame behavior regresses.

Quality was restored at 20:10:00 IST after normal exit. All 28 latest isolated
save files were backed up, copied back and hash-verified; the original executable
SHA was preserved. Backup:
`D:/GTA6-VIctory-Backups/saves/return-from-watch-cost-20261129-200959`.
Capture: `E:/GTA6-VIctory-Data/experiments/watch-cost-20261129/runtime/diagnostics/20261129-200732`.
`watch-summary.json` contains raw rows, selected blocks and count checks;
`result.json` contains the decision and recovery record. No optimization is
merged and no FPS or memory gain is established.
