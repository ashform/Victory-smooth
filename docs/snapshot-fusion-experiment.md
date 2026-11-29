# Bounded final-refresh / snapshot overlap

Experimental branch `codex/perf-snapshot-fusion-20261129`, based on Main
`49ed6113843cbad4368b899f7cb5242f57850505`. Original local implementation;
no borrowed runtime code. Main and Confirmed executables remain preserved.

The confirmed balcony diagnostic attributed 12.642 ms/frame to final buffer
refresh and 8.474 ms/frame to snapshots. These are overlapping preparation
measurements, not additive savings or a predicted FPS gain. This prototype
tries a different scheduling boundary instead of reducing fidelity or omitting
dirty checks.

After all CPU callbacks, fills and texture refreshes, an existing worker first
finishes one buffer's refresh, then synchronously copies its eligible snapshots.
Other independent buffers can refresh at the same time. Snapshot-only owners
can join that final batch. The original global worker join and fallback drain
still precede GPU publication. Empty or small final refresh batches retain the
original path.

Eligibility requires an explicitly identified committed write-back mapping,
ordinary CPU-backed mode, no older pending GPU flight at this submission's
first declaration, and matching owner/submission/baseline allocation identity.
The audit checks full mapped host write spans, source/destination bounds and
conflicts with every queued snapshot. In-place and mapped-card/unknown cases
fall back; kept snapshots are excluded. Workers acquire `merging.write` then
the baseline mutex after their own refresh, retain both during the exact copy,
and never launch nested work while holding these guards. A Weak token alone
would not protect either the baseline allocation or an older GPU writer.

Bounds for the 7600/7800 XT/32 GiB machine: reuse three existing helper threads
plus the submitting thread; at most 8 MiB per snapshot owner, 64 MiB per batch,
256 owners and 16,384 metadata tags. Whole-input planning also falls back above
16,384 queued copies or final refresh owners. No extra GPU buffer or snapshot
allocation is introduced. Memory bandwidth contention and planning overhead
may outweigh any scheduling overlap.

`VICTORY_SNAPSHOT_FUSION` is off by default; `1` enables the bounded path and
`check` additionally compares every fused baseline with its still-frozen source
after the global join. Failed tokens retain the original raw copy. A byte-check
failure leaves all original triples queued and disables fusion for the process.
Check mode is intrusive and cannot establish a normal gameplay FPS gain.

Twelve focused native checks passed in the optimized diagnostic profile, plus
Clippy with warnings denied. These cover byte equality/partial ranges, original
draining for empty or oversized cases, older-flight and unknown/alias rejection,
mixed successful/declined claims, changed generation, planning caps and landing
guards. A generation-counter test does not simulate freed storage: existing
pending ownership still protects the legacy fallback's raw pointers.

The explicit synthetic scheduling benchmark copied 32 MiB of refresh data and
16 MiB of snapshots across 256 owners. Twelve alternating samples gave median
1.686 ms with the original scheduling versus 1.704 ms fused (about 1.1% slower,
with overlapping ranges). This establishes no synthetic improvement. It does
not model the game's variable watch/refresh jobs, title concurrency or GPU.
The next gate is one short byte-check/activity capture: establish eligible bytes
and correct visuals before spending time on a matched FPS comparison. No FPS,
allocation or memory-saving claim is established; do not merge on this evidence.

Evidence, preservation and independent safety reviews:
`E:/GTA6-VIctory-Data/experiments/snapshot-fusion-20261129`. Original saves and
normal launch profile are untouched; 27 isolated save files were hash-verified.

## First gameplay activity gate

The user confirmed the same balcony, still camera, visible game and correct
graphics. The 60.048-second capture saved 12 process samples. Excluding the first
10 seconds, nine reported five-second fusion intervals averaged 94.97 MiB/frame
eligible, copied and byte-checked, with zero mismatch/invalid/conflict/fallback
counters and no logged renderer or shader error. Reported frame intervals
averaged 93.282 ms / 10.727 FPS in check mode. This proves useful activity in
this scene and no detected baseline difference; it does not establish normal
speed, reduced allocations or general-scene correctness. Counters cross interval
boundaries, so tiny differences between eligible/copied/checked means are noise.

The user deferred the normal enabled/off comparison to try another local build.
The experiment stays unmerged and preserved at source
`90e352ab375588a138af3fac995f13522278d379`; executable SHA-256
`14CA3F14BD6B93044CF6542D9AFB9B480007E49B65907AA00C1BF9543EDA65A6`.
Capture: `runtime/diagnostics/20261129-133946`; summary and next steps are saved
in `result.json`. Do not repeat the byte gate by default when resuming.
