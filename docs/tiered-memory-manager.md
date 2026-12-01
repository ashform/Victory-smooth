# Experimental tiered memory manager: first slice

This is the historical first-slice implementation and smoke result. The current
experimental branch's next revision is described in
[range-aware observation](tiered-memory-ranges.md); the original executable and
evidence below remain preserved.

Branch: `codex/tiered-memory-manager-20261129`.
Started November 29, 2026, from Main
`c4620b48b75e4e5f288837a6896534c956f68b11`.
The six existing Quality/FSR/HUD files from preserved runtime
`c793e15fcac49e71cf6931051e470888f248642d` are carried into this branch so
the display baseline remains the selected fullscreen Quality 1440p setup.
No watch/copy-cost probes, foreign runtime code or new dependencies are imported.

This starts the [proposed memory architecture](pc-memory-architecture-research.md)
with a bounded accounting and lifetime foundation. It does not yet choose new
memory placement, remove transfers, infer complete content ownership, or enable
lazy CPU reads. There is no memory-saving or FPS-gain claim.

## What is implemented

`VICTORY_TIERED_MEMORY=observe` enables the first family: live carded Shadows
with a cached CPU staging resource and a separate shader-visible primary buffer.
Unknown/scattered/private sources are still accounted as nominal resource widths
while their backing identity remains Unknown. GPU-primary fallback can itself be
system memory; these widths are not a residency/VRAM measurement.

The bounded ledger records scalar owner/nonce leases, CPU staging width, primary
buffer width and an optional source range. It keeps no Section, COM, Shadow,
mapping or payload references. Old leases cannot unregister a replacement owner.
Entry removal describes a projection ending; other COM holders may keep the
actual resources alive. Baseline twins, textures, FSR, other families and hidden
driver allocation costs are outside its width accounting. Whole DXGI usage is
sampled separately for budget advice.

The existing VIEWS metadata has an observe-only sidecar:

- Every trusted section registration gets a monotonic lifetime ID. Mapping
  notifications capture that lifetime immediately; a reused handle or later
  registration cannot bless an older view.
- Identity is section-registration lifetime plus byte offset. It does not
  canonicalize separately duplicated OS handles the runtime does not identify.
- A separate nonzero even mapping-notification revision protects observations.
  The resolver also checks the existing mapping-operation epoch for a stable
  even interval. These revisions are not content versions.
- Only a complete continuous section run is resolved. Holes, scatter, overflow,
  unknown registration, cap exhaustion or races produce Unknown.
- Existing map/unmap/alias, protect/free and synchronization operations retain
  their original behavior. No extra host mapping or `beside()` view is created.

Limits: 1,024 identity sections, 4,096 identity map associations, 256 spans per
resolve, 4,096 projection leases and 2,048 distinct section identities in the
ledger. Exhaustion never evicts game resources or changes copying. Resource
width totals are tracked separately from source-coverage interval unions.
Overlapping source coverage is a candidate relationship, not avoidable allocated
memory or proof that GPU versions match.

Creation-time identities become stale after any mapping notification, including
an unrelated one. This first slice deliberately has no re-resolution or reuse
path. Periodic reporting validates the sampled notification revision around its
snapshot; races become Unknown. High stale/Unknown coverage is a limitation of
this first slice, not evidence that aliases or possible reuse are absent.

Copy-path counters report requested ordinary refresh bytes, before knowing
whether the read succeeded or fallback was needed. They do not measure avoided
copies, all transfers or successful physical traffic. Counters have no hot
registry lock. Periodic work is bounded and uses the logger thread. Per-frame
rates use internally counted presents; asynchronous swaps can skew interval
boundaries. The log does not expose the raw denominator.

The pure budget planner observes the current global local-memory budget and
usage, with safety headroom and hysteresis. It never admits or reserves an
allocation. CPU cache admission stays Unknown without separate RAM-pressure
telemetry. No 12 GB VRAM / 8 GB RAM cap is installed. Content ownership stays
Unknown; eager CPU publication and merge provenance remain authoritative.

## Recovery and preservation

Main and the normal desktop launchers retain their previous runtime behavior.
Exact recovery pointers:

- Main: `codex/rollback-before-tiered-memory-20261129` at
  `c4620b48b75e4e5f288837a6896534c956f68b11`.
- Quality: `codex/rollback-quality-before-tiered-20261129` at
  `c793e15fcac49e71cf6931051e470888f248642d`.
- Normal Quality executable:
  `D:/GTA6-VIctory-Builds/quality-1440p-fullscreen-c793e15fcac4-20261129-165412/victory.exe`.
- Quality SHA256:
  `9060373B3E6C247744D566B511749D70EAEE3F5B79380C7EECBE863676A6BAE0`.
- A second verified executable copy, original profile/build/launch manifests and
  recovery record are in
  `E:/GTA6-VIctory-Data/experiments/tiered-memory-20261129`.
- All 28 original save files were backed up and hash-verified before preparation:
  `D:/GTA6-VIctory-Backups/saves/before-tiered-memory-20261129-204027/data`.
  The experiment has its own `data` folder. Original saves are not replaced by
  launching or building this branch.

The preserved normal launcher is
`E:/GTA6-VIctory-Data/launchers/Play-Main-FSR-1440p.ps1`.
Close an experiment normally before launching it. Experimental save progress
remains separate; carrying it back requires backing up both folders and verifying
the copy. Never force-close the game or delete saves to roll back.

## Build, run and next work

Desktop helpers: `Play VIctory Tiered Memory Test.cmd` starts the isolated
observe build. `Play VIctory Before Tiered.cmd` uses the extra frozen executable,
profile and build manifests in the experiment folder, with the original Quality
save folder. The rollback helper does not switch source branches or replace
either save set. Its import check passed using the preserved executable hash.
Both helper scripts live outside Git under `E:/GTA6-VIctory-Data/launchers`.

Tools remain on E:, while the warmed compiler/cache/build/TEMP stay on D:.
The isolated builder and launcher live in the experiment folder; they pin the
branch, exact commit, immutable executable hash, SDK identity, Quality preset and
save directory. `build.json` records the executable after a successful build and
import check. No global latest-build or normal launcher is replaced.

The first checks target identity, handle reuse, aliases, partial unmap, caps,
stale epochs, nonce lifetimes, source interval unions and budget hysteresis.
Clippy, compilation without diagnostics and a fresh executable/import check are
required. One short familiar-scene run can establish whether the hooks register
useful coverage and preserve visuals. It cannot establish an FPS improvement.

Next, use actual coverage to choose one compatible, current buffer family and
add bounded revalidation/lifetime accounting. Content versions and transfer
reuse require complete alias/reader/writer/merge proofs. Any resource movement
or copy elision is a later feature, tested separately with today's eager fallback.
The smaller publication-sharing proposal stays recorded as a separate candidate.

## First validation

Fourteen focused tests passed with observe mode enabled and disabled. They
cover native alias mappings, handle reuse, partial unmap, identity limits,
source unions, stale epochs, nonce lifetime, budget hysteresis and snapshot races.
Two existing view/section-registry regression checks passed. Application Clippy
and compilation without diagnostics passed. A final snapshot-consistency test
checks that a racing registration does not mix two accounting samples.

The independent challenger found no game-coherence blocker. Its reporting fixes
were incorporated: mapping revisions are checked around snapshots, a raced sample
invalidates the original sample's source coverage, requested bytes are named as
requests, and CPU cache admission remains Unknown. There are no new resource
references or changed copies. Build/import and gameplay results remain separate
stages and are recorded in the experiment manifest as they occur.

The optimized diagnostic-profile executable built from
`ee9128d562678d682c766e3e4e1515501245bd72` passed its import check:
`D:/GTA6-VIctory-Builds/tiered-memory-quality-ee9128d56267-20261129-205628/victory.exe`.
SHA256: `C0C61AB000A3A1A7075A542955791610C84BFF94BDAEC33B3F3FC8BFB18A984E`.
## Balcony smoke result

The November 29 balcony capture completed for 30.5 seconds. The user reported
correct graphics. Stillness and visibility were requested at capture start;
they were not independently verified. The executable stayed running afterward.
Evidence: `BALCONY-TIERED-OBSERVE-20261129` in the bottleneck catalog and
`E:/GTA6-VIctory-Data/experiments/tiered-memory-20261129/balcony-evaluation.json`.

The observed ledger snapshots report 49 tracked buffer pairs and 705,495,040
nominal bytes (672.8125 MiB) on each staging/primary side. All 49 source
identities are Unknown; no known backing identity was registered. Projection
ledger cap rejections are zero, which does not rule out separate identity
sidecar limits. There is no demonstrated copy reuse, memory saving or FPS gain.

Code review identifies a mismatch to address: this resolver accepts only a
continuous range in one registered section, while the preserved preset splits
physical allocations of at least 1,024 MiB into 2 MiB sections. Larger or scattered
buffer ranges can cross those sections. The current log does not classify the
49 failures, so this is a known coverage limitation rather than their proven
cause. The first slice also cannot re-resolve a creation-time failure.

Next: bounded per-range/fragment identities and reason-coded Unknown outcomes,
including section/map admission limits, missing registration, holes/scatter,
span limits and remap races. Keep the 2 MiB consistency preset. Revalidation
must follow section lifetime and remaps, with no payload reads or hot copy-path
registry lock. A successful identity still does not prove matching content
versions or permit copy elision. Broader gameplay coverage remains untested.
