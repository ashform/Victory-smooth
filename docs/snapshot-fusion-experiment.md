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

## Normal-speed comparison on fullscreen Quality

Resumed at the user's request on
`codex/perf-snapshot-fusion-quality-20261129`, based on fullscreen Quality
`c793e15fcac49e71cf6931051e470888f248642d`. A Git comparison confirms that
Quality's GPU base matches the original prototype's base exactly. The complete
GPU subtree after integration matches `90e352ab375588a138af3fac995f13522278d379`.
The twelve earlier native checks and byte gate therefore apply to the unchanged
GPU implementation; they are reused evidence, not newly executed tests. Fresh
application Clippy passes with warnings denied; build/import checks follow.
The synthetic benchmark and intrusive byte check are not repeated.

Use one executable and two isolated save copies from the same starting snapshot.
The control has `VICTORY_SNAPSHOT_FUSION=0`; the enabled run uses `1`, never
`check`. FSR Quality, fullscreen 2560 x 1440, separate 4K HUD, RT/FG off and
all other CPU/memory settings stay equal. Capture one short repeatable stationary
view per run; scene, camera and visuals require user confirmation. No long route
or repeated small-difference test is planned without a new reason.

Evidence and helpers are in
`E:/GTA6-VIctory-Data/experiments/snapshot-fusion-quality-20261129`.
The current Quality executable/profile and all 28 latest save files were
preserved; a D: backup and independent off/enabled copies were hash-verified.
Main and the usual desktop Quality launcher remain the fallback. Normal-speed
results below establish activity but no useful FPS gain. The existing synthetic
result was not faster either; keep the prototype unmerged.

The Quality integration's runtime source is
`d5aa61f298dfa6711e77f2b1c96cbe42c5ec62fa`. Fresh Clippy, build and import
checks pass. Its executable SHA256 is
`BA92B6888D5FB5D509A0764780613606C9887F6B15F1B06B173EB0CF8A3C0B65`;
snapshot: `D:/GTA6-VIctory-Builds/snapshot-fusion-quality-d5aa61f298df-20261129-181500/victory.exe`.
`comparison-contract.json` verifies both variants use this same executable and
only the fusion setting changes. The off control launched at 18:15:20 IST;
the later confirmed-view captures and restoration are recorded below.

## Normal-speed result: no useful gain

Same-build balcony captures, ten reported intervals each after excluding the first
ten seconds:

| Variant | Mean FPS | Mean frame time | Median frame time |
| --- | ---: | ---: | ---: |
| Off | 11.45 | 87.4 ms | 86.7 ms |
| Enabled | 11.47 | 87.3 ms | 87.05 ms |

Fusion was active at about 89.43 MiB/frame with byte checking off. The separately
reported snapshot phase fell from 7.9813 to 1.7298 ms, while the refresh phase
grew from 15.125 to 21.2468 ms. These overlapping measures show changed scheduling,
not eliminated copies or additive FPS savings. Whole-frame time did not improve
usefully. No renderer or shader errors were logged; the user initially confirmed
correct graphics in both runs. No allocation or memory-saving gain is established.

The first enabled capture was interrupted when the user jumped away from the
view. It is retained with an invalid-for-comparison marker and entirely excluded.
Only the fresh 18:22:58-18:23:58 capture is compared to the 18:17:18 control.
The user returned to the balcony; exact camera/visibility is not independently
verified. Mean draws differ by about 0.83%, and scene/run-order effects remain.
This is one short stationary pair, not route or lifetime coverage.

Keep the prototype unmerged and off. Restore the preserved Quality executable
with verified latest saves after normal exit. Do not repeat this scheduling-only
experiment without a new hypothesis. The next design should target avoidable
work or bytes on an evidenced critical path. Exact results and source offsets
are in `comparison-result.json` and the two `result-off/enabled.json` files in
the Quality experiment folder. No additional native/byte/CPU benchmark rerun was
needed because the GPU implementation remained identical to the prior gate.

After the comparison, the user reported no new graphical problems. The enabled
game closed normally at 18:26:43 IST. The original fullscreen Quality executable
was relaunched at 18:27:27 with fusion and FG off. All 28 latest enabled-run save
files were copied back and hash-verified after backing up both folders to
`D:/GTA6-VIctory-Backups/saves/return-from-snapshot-fusion-quality-20261129-182725`.
Exact save hashes and executable identities are in `quality-restoration.json`.
