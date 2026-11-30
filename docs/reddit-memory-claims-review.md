# Review of the Reddit memory-architecture posts

Reviewed on 30 November 2026 for Ryzen 5 7600, RX 7800 XT 16 GiB and 32 GiB RAM.
Local source: `codex/wb-copy-shapes-20261130` at
`a5ecf429d7127bf4baf8cbffd7f855ca0fa1495a`.
Reference-only review: no external runtime code imported, build performed,
game launched, preset changed or saves written.

The two posts identify relevant engineering work, but do not establish a
60–120 FPS result, a 16 GiB total RAM requirement, or a recoverable percentage
of frame time on this PC. Optimizing the compatibility layer's allocations,
transfers and synchronization does not inherently require the game's source.
Correctness and achievable speed still require evidence for this build.

Posts: [source-code discussion](https://www.reddit.com/r/FitGirlRepack/comments/1y8plae/you_do_not_need_gta_vis_source_code_to_fix_the/)
and [five-track proposal](https://www.reddit.com/r/FitGirlRepack/comments/1y7in56/why_gta_vi_on_pc_victory_is_stuck_in_singledigit/).
Their concrete references were followed to primary PRs and source snapshots.

## Candidates and overlap with our base

| Reference, exact head | What the inspected code does | Local decision |
| --- | --- | --- |
| [PR 3585](https://github.com/Marvisak/VIctory/pull/3585), `af08b8b11f28adeb1e355620cfa7ea20751e8491` | Plans refreshes before taking dirty pages under a shared guard-lock round. | Relevant mechanism for remaining guarded-view synchronization; adapt to our journal architecture rather than import the old planner. |
| [PR 3615](https://github.com/Marvisak/VIctory/pull/3615), `3de765353ca1432513698df784ef7bbbd57bf371` | Promotes eligible hot private write-watch pages, polls them in batches, and hands them back to protection tracking when needed. | Useful invariants and regressions; no demonstrated eligible local bottleneck. |
| [PR 3312](https://github.com/Marvisak/VIctory/pull/3312), `576188a19138f080571975c5f56063460528e11a` | Adds GPU-local shadow buffers and metadata with synchronization changes. | Our base already has carded buffers; inspect only missing metadata/placement paths if measured, rather than duplicate the stack. |
| [PR 2389](https://github.com/Marvisak/VIctory/pull/2389), `6b91df4a749da833855518ea01f9aab2a5173807` | Allocates streamed texture mip backing sparsely. | A related implementation already exists locally in `tiles.rs`, disabled by default. Potential VRAM experiment, not a new imported feature or FPS result. |
| [PR 2398](https://github.com/Marvisak/VIctory/pull/2398), `13ac07b570b806fbe77434a6240b6f6d190b063e` | Links mesh/pixel translation to prune unused mesh outputs within the 32 KiB output budget. | Specific graphics candidate. Local count tightening exists; linked translation symbols are absent. First require matching pipeline refusal evidence. |

The inspected diffs contain GPU/shader source changes, not installer or process
launch changes. They were read as text; no external scripts or binaries were
executed. This is a targeted source review, not a complete security certification.

## Why the tracking PRs cannot be stacked unchanged

The latest PR 3615 fixes the earlier promotion/arming race: `Tracked::arm`
unconditionally takes `GUARDS` before `Saved`. It also preserves polling during
the transition from writable hot tracking back to guarded tracking. The older
race reports describe superseded heads, not a reproduced defect in this head.

Its poll still lives in `take_split`. PR 3585's planner reads a changed set and
can return early when that set is empty. Combining the two without adapting that
decision can miss a write that has not faulted. Poll before the empty-plan
decision, or retain watched-page interest through planning; polling only inside
the final take is insufficient if planning skips it. Preserve the clipped-range,
multiple-holder and concurrent arming regression scenarios.

Our `watch.rs` uses journal epochs, `PUBLISHED` bits and ordered `Claims`, rather
than those PRs' original per-copy changed-set design. This prevents a mechanical
cherry-pick from constituting a valid local implementation.

## What our existing measurements change

Local `kernel_written` already uses `GetWriteWatch`, and `ask_ahead` batches nearby
private-pool queries. `Batch::flush_all` already asks ahead and refreshes on
workers. Known/protected views are deliberately excluded from the kernel pool
batch and enter guarded-view processing instead.

The existing watch-cost sample identifies guarded-view work in the flush path,
not a measured hot private-pool polling bottleneck. The coarse 25.672 ms worker
elapsed observation is not exclusive frame time or PR 3615's eligible saving.
The later detailed capture includes nested and differently scoped phases;
its numbers must not be added or subtracted to promise an FPS gain.

The current Quality profile enables `VICTORY_RELAY=1` and
`VICTORY_RELAY_COPY=1`. The source already supports late submission and separate
landing. The posts' universal per-submission wait description therefore does not
describe this preset. Remaining waits may enforce real visibility/lifetime
dependencies and cannot simply be removed.

The last street census ruled out only the mismatched-alignment CPU vector-copy
candidate in the supported ordinary WB route. It did not measure CPU consumption
of GPU readback, nor disprove broader coherence improvements.

Local evidence: `BALCONY-WATCH-COST-20261129`,
`LEGACY-BALCONY-P6-GUARD-AB-20261127`,
`STREET-WB-COPY-SHAPES-20261130`, and the `readback-snapshot` target in
`docs/bottleneck-samples.json`.

## Architecture claims that need qualification

The primary [RFC discussion](https://github.com/Marvisak/VIctory/issues/3703)
contains a Linux experiment reporting approximately 0.3% sampled CPU reads of
copy-back data, alongside graphics/streaming regressions and much lower FPS at
high draw counts. It also includes counterexamples to a universal submission-wait
bottleneck. These are external, configuration-specific reports, not an exhaustive
proof that 99.7% of our readback can safely disappear. Negative access sampling
cannot establish the absence of future or unobserved reads.

The [Kelvaroq README](https://github.com/stellarr-studio/kelvaroq/blob/6fdf85a5f99d09cf4eb9e5ac6e9fe2f41e178817/README.md),
reviewed at `6fdf85a5f99d09cf4eb9e5ac6e9fe2f41e178817`, separates its advertised
experimental memory layer from its public build. Its GPU-only timing is not
whole-frame throughput or proof for the 7800 XT.

Lazy CPU materialization remains an architecture direction. It requires canonical
backing/alias generations, all CPU observation paths including internal/kernel
access, partial CPU writes, complete GPU writers, and safe fault/queue lifetimes.
Our current tracker does not establish those contracts. Shader dirty marks cannot
be dropped for unknown raw-address writes merely because one view looks GPU-only.

Likewise, a matching 64 KiB tile size does not establish matching console/host
texture layouts or packed mips. Microsoft documents adapter-specific packing and
resource-specific tiling queries. Sparse backing, GPU detiling and alias reuse
are separate engineering tasks. See [texture layouts](https://learn.microsoft.com/en-us/windows/win32/api/d3d12/ne-d3d12-d3d12_texture_layout)
and [GetResourceTiling](https://learn.microsoft.com/en-us/windows/win32/api/d3d12/nf-d3d12-id3d12device-getresourcetiling).
Write-watch also requires an eligible `MEM_WRITE_WATCH` allocation; it is not a
replacement for every mapped section. See [GetWriteWatch](https://learn.microsoft.com/en-us/windows/win32/api/memoryapi/nf-memoryapi-getwritewatch).

## Next action for this PC

Keep the existing default-off publication-only guard-sharing proposal first.
Use PR 3585's batch-boundary and overlapping-holder tests as design references
for reducing the remaining guarded-view synchronization in our journal path.
Do not repeat the older coupled P6 toggle that showed no credible gain.

Validate alias, remap, partial-range, mixed-mode and forward-progress behavior
before one short normal-speed gameplay comparison. Only extend to hot private
write-watch promotion if local traffic demonstrates that separate opportunity.
Keep every authoritative GPU upload and eager fallback throughout this step.

The higher-draw translation/descriptor path is a parallel profiling lead for
actual driving, not a license to import a cache without descriptor mutation,
view lifetime and fence coverage. Mesh output linking is a separate visual lead
conditioned on matching refusal logs. Sparse mips are a separate budget test.

Pinned PR metadata, patches, RFC comments and the README are preserved at
`E:/GTA6-VIctory-Data/reviews/reddit-memory-claims-20261130`.
