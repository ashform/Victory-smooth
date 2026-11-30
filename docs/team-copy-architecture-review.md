# Team decision: measure removable cost before choosing an architecture

Review date: November 29, 2026. Review base:
`a131f3f2096b9336c3be3d982ff6c44afb86718a`; selected Quality runtime:
`c793e15fcac49e71cf6931051e470888f248642d`; unmerged census:
`b3dd75a35da06f28301ad1493dc905c26c96f343`.
PC: Ryzen 5 7600, RX 7800 XT 16 GiB, 32 GiB RAM.

The user requested a solution reviewer, a fork scout and an independent
challenger. All three reviewed source/evidence without changing the game,
presets, saves, runtime source or executable. No new gameplay comparison,
foreign-code execution, build, dependency installation or latest-tip survey
was performed. This review uses pinned earlier sources.

## Roles and debate

- **Census solver:** designed a narrow current-destination observation gate,
  with explicit initialization/ownership coverage and Unknown fallback.
- **Fork scout:** compared actual missing mechanisms in metralhas and XEN
  against our base, including previously tried NVIDIA/Skornuta trimming.
- **Challenger:** challenged safety, sampling and whether the proposed work
  removes a material cost. This moved cost attribution ahead of a destination
  probe. It also corrected the root reviewer's initial copy-path assumption.

Full reports and evidence are preserved outside Git under
`E:/GTA6-VIctory-Data/reviews/team-copy-architecture-20261129`:
`census-solver.md`, `fork-scout.md`, `challenger.md`,
`normal-cost-context.json` and `decision.md`.

## Important corrections

Our default read path already uses fault-recoverable `safecopy::copy`
(`host.rs:8991`, `safecopy.rs:380` in the review base). ReadProcessMemory is
the explicit `VICTORY_SAFE_COPY=0` fallback; the selected profile has no such
override. The historical kernel-copy wording is stale. A proposed new fast
memcpy path would duplicate an existing capability.

The census measured source repetition, not an already-current destination.
Only 5.537% of scoped traffic was sampled; 49.1% of the sample had no prior
reference. Global mapping changes, key shapes and caps limit history. No 35%
global saving, removable byte count or FPS gain follows.

The existing normal Quality control, limited to its 10-60 second window,
reports broad moves of 9.953 ms/frame and watch work of 21.898 ms/frame across
workers. These are different, overlapping scopes. Logical checked coverage
is not physical memory traffic. Neither can be assigned to the census's copy
family, added to frame time or treated as recoverable savings.

## Execution ranking

| Priority | Work | Acceptance or rejection gate |
| --- | --- | --- |
| 1 | Cheap cost attribution for the exact census copy family | Separate original fault-safe read, sparse fallback, refresh/watch work, dirty bookkeeping and observer overhead. Continue only if that family has material preparation cost and relevant wall tails. |
| 2, conditional | Bounded exact destination PRE/POST observation | Establish initialized exclusive WB spans; retain the original copy and every coherence update. Measure actual idempotent stores, without treating them as avoided reads or transfers. |
| 3, alternate if copying is cheap | XEN command-object reuse/grace census | Prove substantial fresh allocator/reset cost or unique grace-only retention. No repeated trimming test or cleanup-counter-as-FPS claim. |
| 4 | Narrow broader direct-placement eligibility audit | A real byte-removal architecture, but require a material eligible CPU-produced/read-only family plus physical-generation, CPU-reader, remap, alias, pinning and fence proof. |
| 5 | XEN direct-entry readiness memo | First prove it delays the normal dependency chain and validate intra-frame CPU/alias/remap invalidation. Descriptor equality alone is insufficient. |

Priority 1 is the next implementation task. It adds no copy skipping, new
destination reads or GPU allocations. Reuse existing timestamps where possible;
do not include hashing/comparison time in original-copy cost. Aggregate worker
time is work, not automatically wall time saved. If copying is cheap and watch
or preparation dominates, redirect the investigation before adding another probe.

For priority 2, `known/again` is only a selector. The copied mutex remains held
through `take_all`; assigning its timestamp before copying is not itself a
demonstrated race. Require explicit prior completed-copy coverage keyed by
nonrecycled Shadow identity and exact offsets, live WB provenance, stable mapping
and ownership over BEFORE/COPY/AFTER. Caps, eviction, gaps, failure, remap and
unsupported routes mean Unknown. Do not retain a Rust destination slice across
the original write; use bounded owned scratch. Keep `changed/card_changed`,
snapshots, sends/fetch provenance and eager CPU publication.

Even exact equality may save only stores while retaining fault-safe source
reads and adding scratch/comparison work. Reject the optimization if those
costs outweigh the saving. First-use, partial initialization, failed copies,
remap/reuse, delayed overlapping flights and equal staging/different GPU data
are required changed-path cases before any actual elision.

## Pinned fork findings

**Metralhas broad direct placement:** local hybrid
`e3b64a7ac524667e305fa056ec2d8b51a037686a`, supplied-tree SHA256
`d26154d6ab89f5e17d0e9fc7b0886ef1a9a1bc9fab667ecd24715847508533fe`.
Authentic upstream URL/revision remains unknown. `port.rs:105-132,177-249`
broadens admission beyond the low graphics region and can remove a mirror and
its refresh/send/fetch work. Main already has low-region placement and raw
in-place constants; `port_cbv.rs` is identical between these pins. The missing
delta is admission/coherency/lifetime scope, not another constants port.
The source's CPU-reader assumptions and 8 GiB broad pin allowance need a
different bounded justification for this 32 GiB machine. Preserve our 2 MiB
section policy. Earlier unmatched positive street reports and contradictory
city/visual results remain evidence limits; do not replace the base.

**XEN landed command-object reuse:**
<https://github.com/crossducking/RAZDA4A-XEN/commit/46723850df3571a45b3de06dde6a24ee9e04863a>.
`list.rs:392-404`, `host.rs:7834-7840` separate retained payload from immediate
command-object reuse. This is distinct from the NVIDIA/Skornuta idle trimming
already tried without a confirmed FPS gain. Both GPU work and CPU landing must
finish before reset; repeatable recordings, descriptors and merge payload remain
pinned. Measure actual AMD allocator/retention behavior rather than importing
NVIDIA memory-per-allocator claims.

**XEN direct-entry memo:**
<https://github.com/crossducking/RAZDA4A-XEN/commit/6d62e1f5776a17b4d86ae13e02b33d17ab3341d1>
([PR 10](https://github.com/crossducking/RAZDA4A-XEN/pull/10)).
`draw.rs:4131-4212,5508-5523` reuse readiness for a frame/list context. This is
different from merged descriptor batching, but does not establish the
cross-submission validity needed by our temporal census. Require all relevant
CPU/alias writes and remaps to invalidate the memo, or strengthen its key.

No foreign patch is approved for import by this review. Scoped source inspection
is not a security audit of the whole fork or its dependencies/binaries. No
foreign helper was executed. Broad PORT_ALL, lazy readback, relaxed ReBAR limits,
hash-based global memcpy caches and unchanged no-gain fusion/trim experiments
stay outside the next patch.

## Outcome

Keep the current base and Quality play preset. Continue the census with the
cheap cost gate, conditionally prove destination state, and use the pinned
architectures as references for specific measured gaps. The review establishes
a ranked plan and corrected contracts; it establishes no new FPS or memory gain.
