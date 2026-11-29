# A2 sealed effects projection: first cost gate

29 November 2026. Original implementation on
`codex/perf-effects-plan-20261129`, based on Main
`4176dfbfb088ff8e59bd79401c8b3e7ee329da07`. No external source imported.

**Keep this prototype unmerged and off.** It passed the focused checks, but the
construction-inclusive CPU test did not establish a win for a recording used
once. Its repeated-recording advantage has not been shown to apply in gameplay.
No full game executable was published or launched with this change.

## Implemented boundary

`host/effects.rs` wraps `Deferred.copies` in `Steps`. Every mutable access clears
its optional sealed index, including same-length edits, coalescing, splice,
mutable slices and mutable iteration. Successful `HostList::close`, after
`take_coming`, can seal the index when `VICTORY_EFFECT_PLAN=1`. Reset replaces it.
Missing, invalidated or over-budget indices retain raw traversal.

The index holds only step indices and ranges, with no new Shadow Arc owners.
It groups refresh spans and deduplicates exact GPU-write declarations. Only
ask-once, stale-under-flights and declared-writes use these projections; they
keep their current submission-level aggregation and live predicates. Ordered
execution, refreshes, snapshots, bytes, merges, list scheduling and the submission
lock are unchanged. This is a metadata foundation, not the proposed scheduler.

`VICTORY_EFFECT_PLAN_CHECK=1` compares sealed metadata against an independent
sorted-map traversal and falls back on mismatch. Tests separately exercise live
predicate changes. This checker does not prove gameplay or alias correctness of
an entire renderer; no cached dirty answers or new physical alias model is used.

Limits: 65,536 source steps, 256 KiB index-vector capacity per list and 32 MiB
aggregate retained index-vector capacity. Construction maps/checker storage and
existing Steps are not included in that retained-byte quota; per-input limits
bound their size. An allocation failure still follows the process's normal
allocation policy. Off preserves semantics but the new wrapper/filter iterators
are not a literal zero-cost legacy path.

## Focused checks

Nine checks passed, plus the explicitly run CPU cost test; Clippy with warnings
denied passed. Tests cover old/new projection equivalence, repeated occurrences,
distinct owner identities over overlapping bytes, execution cuts, same-length
edits, aside splice, mutable iteration/reset, live predicate answers, unchanged
Arc ownership, caps/overflow, shared quota admission and corrupted-index checks.

The first test run exposed an error in the test adapter: the raw fallback was
compared before applying the production consumer's existing exact-write dedup.
The adapter was corrected to include that unchanged consumer behavior; no
production write declaration was dropped to satisfy the test. Earlier build/test
output remains session history; final logs record the corrected checks.

## CPU cost experiment, not FPS

Synthetic stress stream: 29,525 effects containing 20,000 refresh requests,
4,500 owner identities and interleaved writes/other effects. The shape is
informed by source comments, not a measured current recording. Each result is
100 iterations including plan construction, old-plan destruction and all three
analytical consumers. No GPU or game ran during this CPU benchmark.

| Recording uses | Original loops | New path off | New path on |
| --- | ---: | ---: | ---: |
| 1 | 467.658 us | 512.276 us | 498.451 us |
| 8 | 2,195.837 us | 2,745.934 us | 1,398.858 us |

Retained index-vector capacity in the synthetic indexed case: 212,992 bytes.
These are one sequential microbenchmark's results, subject to compiler/cache/
run-order effects. They show no demonstrated single-use benefit, an off-path
overhead concern, and a repeat-use hypothesis rather than a gameplay gain.
Do not convert these figures to frame time or claim an FPS improvement.

## Next design gate

The new normal balcony capture identifies queue gaps while the submitter works,
but does not establish that these metadata loops dominate those gaps. In that
capture the existing find-watch-ranges aggregate was only about 0.646 ms/frame;
list-step/refresh/snapshot/landing work is larger and overlaps it.

An alternative can build a submission-local refresh union once, with consumers
using it directly instead of rebuilding global maps. Share only ask/stale/retry
metadata initially; pending/dirty/merge answers remain live after each landing.
Keep pre-submit `joinable` and post-CPU-callback declared-write scans separate
until mutation/generation validity across callbacks is enforced. The agent's
`next-design.md` records that timing boundary. Preserve the original disabled
loops in any next version, avoiding this prototype's off-path overhead.

Before another optimization, split measured reset/refresh/snapshot/landing
costs or trace the confirmed scene's blocking chain with the existing short
timeline. Do not automatically replace a failed metadata gate with a larger
refactor. The [architecture roadmap](base-architecture-roadmap.md) remains the
design reference.

Evidence: `E:/GTA6-VIctory-Data/experiments/effects-plan-20261129/`, including
`result.json`, `effects-tests.log`, `cpu-bench.log`, `clippy.log`, preservation
and design notes. The Main/Confirmed executables and original saves are intact.
