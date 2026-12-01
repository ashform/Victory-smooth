# Architecture roadmap for our own base

29 November 2026. **Design proposals, not implemented optimizations.** RT is
deferred at the user's request. This review uses local source and our preserved
measurements; no new fork search, build, preset change or gameplay test occurred.
Review source: Main `b48edae86bfd12dade087c7b0a0d63019aea727f`; current runtime
source remains `9ff015f77dbe2be07443794e23a4cf6fbd9c3330`.

Three agents examined preparation, coherence and resource lifetimes, then
reviewed the interactions. Their notes are preserved at
`E:/GTA6-VIctory-Data/reviews/architecture-20261129/`. This document records the
combined recommendation. The designs are new proposals for this base, not a
claim that the underlying techniques are new inventions in computer graphics.

## What we are trying to change

On a console the CPU and GPU can work with shared physical memory. Our layer
maintains PC-side representations and makes their results visible to the title
in the required order. The opportunity is to avoid unnecessary copies, repeated
analysis and overly broad synchronization while preserving the bytes the game
can observe. We cannot turn PC RAM and VRAM into one physical memory pool.

| Preserved evidence | What it tells us | What it does not establish |
| --- | --- | --- |
| STREET-CTRL-1440: 84.328 ms/frame, about 11.86 FPS | A normal native-1440p reference | Today's exact scene or a universal FPS baseline |
| Same sample: 45.311 ms preparation; 16.378 ms relay copyback | Substantial costs worth understanding | Independent savings to add together |
| 227.267 ms recording summed across workers | CPU work is substantial | 227 ms on the frame's critical path |
| Descriptor batching: about 5.4% less worker recording time, inconclusive +0.79% FPS | CPU efficiency alone need not shorten frames | Repeated small CPU changes will compound into 30 FPS |
| Around 28-29 GiB private commitment; ReBAR admission refused near 12,106/14,505 MB local usage | Retention/headroom deserves attention | Physical VRAM exhaustion or a proven memory-bound frame |
| Earlier combined/trim/window trials | Some memory/CPU counters improved without confirmed FPS | That ownership and lifetime architecture cannot help |

The intrusive balcony sample ran around 4 FPS and changed scheduling; its
44.32 ms copyback is not our normal recoverable cost. No exclusive CPU, GPU or
memory bottleneck is proven. References are in `docs/bottleneck-samples.json`.

For scale, 15 FPS needs 66.7 ms/frame and 30 FPS needs 33.3 ms. Moving from
11-12 FPS to 15 requires roughly 20-27% less elapsed frame time. Against the
84.328 ms reference, that is 17.7 ms for 15 FPS or 51.0 ms for 30 FPS. These
are budgets, not predicted gains from any proposal below.

## Recommendation and order

Implementation update, 29 November: the
[first A1 coverage gate](write-footprint-census.md) found zero supported candidates
among 2,734 cached compute programs. All 48 direct-root-UAV compute programs use
the excluded spilled form. This does not disprove broader output contracts, but
the small initial class is not a performance patch. **A2 is the next candidate**;
the initial ranking below is retained as the design decision before that evidence.

Next implementation update: [A2's first cost gate](effects-plan-experiment.md)
passed focused correctness checks but established no single-use CPU gain; it stays
unmerged/off. The [normal Main balcony capture](architecture-balcony-capture.md)
measures queue gaps during submitter work and motivates decomposing actual
preparation/landing/reset costs before the next architecture slice.

| ID | Architecture | Intended result | Entry gate |
| --- | --- | --- | --- |
| A1 | Proven GPU write ranges | Reduce unnecessarily broad snapshots and GPU comparisons | Supported shaders cover meaningful oversized write domains |
| A2 | Shared ordered submission plan | Analyze list effects once; reuse the result in preparation/hazard consumers | Repeated analysis or preparation tails delay useful work |
| A3 | Separate payload lifetime from command-object grace | Reuse genuinely finished temporary storage sooner | Significant bytes are retained only by grace, not live consumers |
| A4 | Physical backing versions and ownership | Avoid unnecessary round trips across compatible representations | Generation, alias and reader coverage can preserve all observations |

**A1 was the first implementation candidate.** First establish its coverage and
normal scheduling relevance. A2 is the CPU alternative if the evidence instead
shows preparation control work blocking the next batch. A3 follows a cheap
lifetime census. A4 is the longer-term destination; a wholesale rewrite is not
the first experiment. All four remain proposals; no runtime change or merge
accompanies this review.

## First use the observability we already have

Our base already has `timeline.rs`, its `record/hooks/report` modules, submission
spans, GPU timestamp lists and wake-up chains. Reuse a very short normal-scheduling
trace with `VICTORY_GPU_TIMING` off. Do not recreate the per-draw profiler that
made the previous diagnostic slow. Existing hooks can still perturb execution:
compare capture overhead and add a bounded coarse-events mode only if needed.

Correlate present, preparation, execution, result landing and the wait that
blocked the title. A present can depend on several submissions; worker totals
cannot substitute for this dependency chain. Read completed GPU queries through
existing completion paths; no new per-list waits or serialization. If GPU work
dominates with little starvation, prioritize its measured pass/transfer cost
instead of expecting A2's CPU savings to raise FPS.

Also count new proposal activity: eligible versus Unknown write bytes, repeated
effect scans, and bytes retained by lifetime owner. Count unique allocations
once and attribute their holders; Arc counts are not allocated bytes. Use
bounded/incremental counters rather than a per-frame walk of the whole heap.
These are go/no-go measurements, not another long gameplay tour.

## A1: proven GPU write ranges

Concrete boundary: `draw.rs::root_uav` currently uses an unsized root address's
range through the end of its Shadow for refresh, binding and write declaration.
Declared writes are already unioned per Shadow, and `Host::card_before` already
compares pieces on the GPU and fetches differences. Another deduplication switch
does not address the breadth of those declared domains.

Add a shader-output contract with two outcomes: **Complete conservative may-write
set** or **Unknown**. Complete means the translator accounts for every possible
store, including widths, predicates and address arithmetic. Instantiate a bounded
constant/affine buffer-store footprint from valid root/dispatch inputs. Begin
with a small supported class; unknown pointer loads, global writes, atomics,
indirect dimensions, unsupported operations, overflow or uncertain aliasing keep
the existing broad path. Cap expanded intervals and coalesce conservatively or
fall back. Version cached contracts with their analysis semantics.

Crucially, split write extent from read extent. A short output does not prove a
short input or permit shrinking a bound UAV view. Keep current refresh reads,
view sizes, three-way merges, eager result publication and title signals.
Initially narrow only snapshot/compare domains for Complete cases.

Stage one classifies coverage without changing execution. Stage two checks
contracts against the old path, then enables narrowing for the supported class.
Observed changed bytes lying inside a contract is useful checking, not proof:
a store can write the same value. Test the analysis with known actual store
addresses, including unchanged-value stores, vector/predicated/boundary cases;
conservative reasoning remains the requirement for Complete.

Source boundaries: `draw.rs::root_uav`; shader `emit/lower.rs` buffer/global
stores; `host.rs::declared_writes/card_before`; `shadow.rs` snapshot/merge.
Reject the performance hypothesis if eligible domains scarcely shrink, added
analysis costs more, or reduced byte work does not shorten normal frame time.
This is a plausible way to reduce wasted work, not a promised saving of 16 ms.

## A2: shared ordered submission plan

At `HostList::close`, after pending recording completes, seal static effect
metadata for that recording. Do not snapshot game data or cache dirty answers
there. Reset/destruction invalidates the recording identity. Submission composes
list occurrences into one ordered plan used by asks, hazard checks, refresh
planning and write declarations instead of independently rediscovering them.

Keep executable closures owned by the existing recorder; `Fn + Send` is not
proof they can run concurrently. Repeated execution of a list has a distinct
occurrence and mutable execution state. Honor part boundaries, CPU effects,
snapshots and unknown operations. Resolve/revalidate descriptors, mappings and
allocation generations at execution, including changes between refreshes that
do not appear as recorded commands. Retain current dynamic watch checks.

First keep the old executor and submission lock. If the timeline later proves
material bulk-barrier tails, use the same plan for per-owner ready tasks within
one submission: an independent owner can finish its refresh/snapshot while
another owner is delayed. Reuse the existing bounded pool. Cross-submission
mutable Shadow concurrency is not this stage.

Source boundaries: `HostList::close/reset`, `Host::submit`, `Batch` and
`shadow::wide_each`. Work stealing, parallel preparation, late flights, relay,
chunked recording and refresh-front paths already exist. Adding more threads
or enabling those paths alone is not the proposal.

Compare plan projections/order against the legacy traversal for aliases,
remaps, repeated lists, reset, CPU writes, opaque closures and part cuts. Reject
if plan construction/retention costs outweigh removed scans or if lower CPU
totals leave the dependency chain and frame time unchanged.

## A3: payload leases, separate from allocator grace

`host.rs::land` deliberately retains completed Detached batches for `bury_lag`
before recycling. This can retain deferred upload/scratch/Shadow payload with
command objects. Descriptor tables already have an earlier release path. Keep
the existing command allocator/list grace, which protects historical correctness.

Separate leases for per-flight temporary payload, CPU result landing, descriptor
generations, merge baselines, queued actions and recording ownership. Reclaim
temporary bytes only after every relevant lease ends. A closed list may be
executed again: recording-owned payload remains pinned until Reset/destruction
or a valid replacement, even after the current flight lands. GPU completion
alone does not make payload reusable.

The first gate is a census: how much is genuinely grace-only, and does it cause
fresh allocation? If most bytes are still recording-, descriptor- or CPU-owned,
reject the presumed benefit. Count shared Shadows once; avoid adding strong
references in metadata caches that themselves prevent release.

Conditionally, improve the existing optional upload queue: bounded immutable
source, copy transfer, then ordered direct-queue publication. Retire source and
bounce storage at their different last-consumer fences, count free plus in-flight
bytes, and preserve direct-upload fallback. `Card::sent` provenance and merge
baselines may need to outlive the source bytes: retain them through fetch/merge
so later CPU writes are not overwritten. A parent COM reference alone does not
protect a reused slice. No relaxation of ReBAR's budget gate is proposed.

Source boundaries: `list.rs::Detached/recycle`, `host.rs::land/relay_land`,
`HostList::scratch_at`, `host/send.rs`, `host/upq.rs` and
`shadow.rs::card_merge_relay`. Tests must delay GPU and CPU completion separately,
repeat closed-list execution, hold queued/described slices, remap/reuse addresses
and poison reclaimed storage. A route/interior/recovery test is justified for
acceptance of lifetime changes. Report commitment, churn, stutter and FPS
separately; lower working set alone is insufficient.

## A4: physical backing versions and ownership

Later November 29 research expands this proposal into
[PC placement tiers and budget/coherence rules](pc-memory-architecture-research.md),
with official AMD/Microsoft references and a pinned partial RHI-rewrite review.
It clarifies why a 12 GB VRAM / 8 GB CPU-cache policy is not a demonstrated
12/8 total-memory requirement. Current guarded-view measurements remain the
nearer implementation target; the original A4 design below is retained.

Give compatible bytes a canonical backing identity, allocation generation and
content versions. A Shadow becomes a projection of those bytes. Per-flight
records identify input/output versions, covered spans, merge baseline, producer
queue/fence and publication obligations. Distinct virtual aliases and Shadows
sharing physical bytes must share hazards. A larger version number alone does
not establish that a producer has completed or ordered a consumer.

Begin with one compatible buffer family and eager CPU publication. Reuse a
valid GPU projection or transfer only required spans between projections when
dependencies and layouts permit it. Separate texture/buffer layouts can still
require separate allocations; the registry alone saves no VRAM. Remap/free
detaches the generation so old flights cannot write into reused addresses.
Partial CPU writes preserve untouched GPU results and existing merge precedence.

Demand-driven CPU materialization is a later research stage. Write-watch tracks
writes, not arbitrary reads; mapping-read guards are not value-coherence guards.
Internal descriptor/texture/indirect readers, kernel copy helpers and raw title
CPU loads all need coverage. Fault-only handling is incomplete. Keep title
signals as publication barriers until that coverage and safe fallback exist.
Bound metadata and retained staging; pressure drains through the old eager path.

This has the largest structural scope and risk. First prove generation/alias
ordering with eager publication, then compatible projection reuse. Defer broader
ownership changes if compatible reuse is rare or registry/pinning overhead
outweighs avoided work. No numerical FPS forecast is supported.

## Shared contract and peer-review decisions

All four designs should converge on a small common interface, not four competing
resource registries: recording generation and occurrence/part order; logical
resource plus physical-generation resolver and projection identity; separate
read/write domains and proof provenance; opaque effects; descriptor generation;
GPU producer/consumer fences; CPU publication, recording and baseline leases.

Unknown means the conservative existing behavior. Do not freeze dynamic data at
Close, infer safe reuse from one fence, add cross-submission Shadow mutations,
discard merge provenance early, or treat generations as synchronization. Preserve
raw twins, UI fixes, quality, game-visible ordering and the confirmed executable,
settings and saves. The first implementation should be opt-in and isolated.

## Next concrete work

1. Use the existing short normal timeline and a bounded A1 coverage/cost census.
   This decides whether write-domain reduction or A2 preparation is first.
2. For A1, build one supported buffer-store contract class with Unknown fallback
   and checking mode; do not begin a wholesale ownership rewrite.
3. Use changed-path correctness checks, then one short matched street scene.
   Expand to interiors/streaming only for coverage or lifetime uncertainty.
4. Promote only demonstrated results. Preserve useful CPU/memory improvements
   honestly even when FPS does not change; stop a disproven FPS hypothesis.

The roadmap is a proposed program of work. No new FPS, memory-saving, graphical
fix or stable architecture has been claimed or merged by writing it.

## Latest gate after scheduling-only fusion

Normal-speed fusion did not improve frame time (87.4 versus 87.3 ms) and stays
parked. The [buffer-copy census](copy-census.md) now measures about 63.15 MiB/frame
in its scoped refresh family. About 1.21 of 3.50 MiB/frame sampled matched earlier
hashes, mainly across submissions in the same owner. This is a temporal reuse
lead, not 35% global savings or proven safe elision. Geometry, remap and sampling
limits are recorded with the sample; no FPS or memory-saving gain is claimed.

Before a reuse implementation, verify that the current destination is still
equal/current and cover every invalidating CPU/GPU write and baseline obligation
for one narrow family. Keep eager CPU publication and all existing barriers.
Do not repeat scheduling-only fusion or promote a global memcpy cache from
content hashes alone. The current Quality executable and saves remain preserved.

## Next leads after the Foxhound port (2026-12-01)

Conservative Quality has a short user visual pass and an estimated 2 FPS gain.
Parallel recording, split preparation/sending, metadata-only copied views,
packed uploads, mimalloc and a release build are concrete mechanisms that can
reduce serialization and host overhead. Individual FPS contributions remain
unmeasured. Original texture waiting/catch-up was restored after Ported flashed;
keep that policy, CPU visibility and required writeback.

The first small candidate is a machine-specific recording-worker budget.
`VICTORY_THIN_THREADS` defaults to 8; the upload, descriptor and landing pools,
title, driver and audio also need CPU time on the 6-core/12-thread Ryzen 7600.
Eight workers are not automatically optimal. After calibrating the prepared
profiler, use one crowded view and change only recording workers, 8 versus 6.
Keep the result only if whole-frame behavior and visuals/audio support it;
do not change other pools simultaneously or assume fewer threads are faster.

The larger A4 candidate is one shared GPU backing for compatible physical buffer
aliases, with tracked writes/remaps invalidating reuse. This extends physical
sharing beyond the existing per-resource caches; it is not a hash-only copy
cache. Start with one eligible input-buffer family and retain eager CPU
publication, producer fences, alias identity and legacy fallback. First census
eligible duplicate projections/bytes and their current cost. The older small
same-submission overlap and failed scheduling-only fusion do not justify a new
claim of large avoidable copies. Required readbacks stay intact.

A bounded latest 1080p excerpt still reports substantial preparation and copies:
one buffer family reports about 20.6 MiB sent and 12 MiB fetched per frame.
Its scene is unknown; timings from different workers/intervals overlap and are
not additive savings. A Quality tail at 30 FPS/72 draws is menu-like and is
excluded from any speed comparison. The profiler still needs calibration before
exclusive CPU/GPU/queue attribution. No new runtime patch or preset was applied
for this review. Evidence: `E:/GTA6-VIctory-Data/reviews/post-port-next-steps-20261201`.
