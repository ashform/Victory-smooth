# Fork review against the saved bottleneck samples

Base reviewed: main `de632f90`, with runtime `9ff015f7`; Ryzen 5 7600,
RX 7800 XT 16 GiB, 32 GiB RAM, Series X native 1440p. This is a source review,
not a new gameplay benchmark. No fork code or executable was installed or run.

Evidence: `E:/GTA6-VIctory-Data/reviews/fork-followup-20261128/review.json`.
Its adjacent JSON files retain exact commits, branch heads, PR metadata and
selected diffs. The compact candidate index is also in
`docs/bottleneck-samples.json`; consult that before reopening full evidence.

## Best next candidates

| Candidate | Our evidence and missing behavior | Decision |
| --- | --- | --- |
| [XEN guard-lock fast path](https://github.com/crossducking/RAZDA4A-XEN/commit/77d7fd4421fae07e4ccf49885f3f0f23be536667) | `STREET-CTRL-1440`: about 49 ms all-thread guard-lock wait in the full capture. Our allocation/write notifications still acquire an exclusive lock even when no relevant blocks exist. | First scoped performance candidate. Skip only empty ranges; keep actual guarded writes and descriptor notifications. Savings depend on how many waits come from these calls; 49 ms is not promised frame-time savings. |
| [XEN moved-mip clamp correction](https://github.com/crossducking/RAZDA4A-XEN/commit/25476f329182c7c8e9d23379f1b83032c7634f92) | `graphics-views` target: our `tiles::show_from` still subtracts the moved mip offset from `ResourceMinLODClamp`. Preserve the resource-level clamp. | Good small correctness candidate for moved tiled views. Port only `tiles.rs`: our queue already returns split-table slots, so exclude that duplicate hunk. No proof this fixes the earlier shop/cutscene artifact and no FPS claim. |
| [KLBF guarded ReBAR uploads](https://github.com/PastiiJay/klbf-lab/commit/cbce8b4099d4f284c387c26e16d4a88109bf1da6) | CPU preparation and bus-access targets; our `upload_buffer` lacks this optional GPU-upload attempt, while required mapped-card/budget helpers exist. | Second scoped performance candidate. Upstream limits individual uploads to 32 MiB and estimated usage to 80% of budget, with ordinary upload fallback. Confirm actual GPU-upload support and usage before judging benefit. |
| [XEN SRV readiness cache and write epoch](https://github.com/crossducking/RAZDA4A-XEN/commit/491bbc7384a370a122bd26b2caa5456c3392fe10) | Our high-draw recording work remains costly. XEN avoids repeating direct SRV/readability preparation across read-only state changes. | Medium-size follow-up. Cache validity must include descriptor generation, live resource, list reset, CPU memory updates, remap/eviction, depth state and every GPU write. Do not conflate it with our accepted descriptor-copy batching. |
| [Flamingo demand-driven readback](https://github.com/JMAN730/project-flamingo/commit/1a7aa791600143da61af6bd7f5be8219982f9d31) | `STREET-CTRL-1440` normal copy-back is about 16.4 ms; repeated GPU writes before CPU access might make some unnecessary. | Larger potential but greater integration risk. Reference unchanged since prior review. Our relay layout differs; every alias, internal reader, fault, remap/free and queue lifetime must be covered. Keep behind the smaller candidates. |

The mip recommendation is supported by Microsoft's description of
[D3D12_TEX2D_SRV](https://learn.microsoft.com/en-us/windows/win32/api/d3d12/ns-d3d12-d3d12_tex2d_srv):
the clamp specifies the accessible mip level of the resource. Test nonzero
clamps and both 2D/array views; a cleanly applicable patch is not validation.

For ReBAR, keep the feature opt-in and ordinary upload fallback on this PC.
The saved normal street dedicated-use mean was about 11.9 GiB, so the budget
guard may often refuse it. Do not force allocations to obtain an apparent win,
copy a larger-machine threshold, or equate this with general RAM reduction.

## Findings that avoid wasted work

- XEN's fused AVX2 `Shadow::take`,
  `56c30802dbf4caa35cf9a5bbdd79c55e56c143fc`, changes a specific changed-card
  upload path and lowers parallel thresholds. Our `word_runs_put` already
  exists, and the normal control's counter reported **0.0 MB** in the changed-card
  take path. Do not prioritize its SIMD hunk or turn on `SEND_CHANGED` just to
  make that hunk active. Parallel-threshold changes are a separate hypothesis.
- [Vilocity's alpha-preserving fog fix](https://github.com/voidopcode/vilocity/commit/59e192326f1a7dea4580fd484d3f5c1a1782d1d9)
  matches our older `float3` AIR shader. However, `VICTORY_AMBIENT_AIR` is unset
  and defaults to zero in normal play. This conditional correctness fix does
  not explain current glitches while that pass is disabled.
- KLBF PR #182 (`69baf89fe8aa…`) is an optional 256-stripe descriptor-retention
  change, not removal of a single global mirror lock: our base already has
  keyed slow-path locks and a quick-read path. It needs a demonstrated
  descriptor-lock problem; grouping retained references can introduce contention.
  PR #176 (`01e39a08fe68…`) replaces console-instruction fault/patch handling.
  No console-instruction fault sample establishes it as our current bottleneck.
  Neither author test output is local validation.
- Biskwit's `7bfa28d09ae0cf96a7d1089d996d4bb6bc67c292` fixes published-send
  ordering when a copy queue cannot be created. Our base has no corresponding
  `split_send`/published-send path: retain as a dependency warning, not a patch
  to apply by name. Do not port removed waits from that fork.
- New Marvisak commits fix stale scalar-register analysis, cross-page write
  marking, null aliases and depth bounds. Our shader memory model and trackers
  differ from those patches; the null-alias patch does not apply directly and
  our source lacks its `alias_source` entry point. They need targeted semantic
  ports/reproductions, not a batch cherry-pick. Enabling missing GPU work may
  increase cost. No specific prior artifact was traced to these changes here.
- NVIDIA's two newer default-branch commits are issue/workflow changes, not
  new allocator/runtime improvements. RDNA, Lite, Hydra, DexNom and Flamingo
  default heads were unchanged in this refresh. Previously inconclusive tiny
  lookup/coalescing/bundle tests are not rerun.

## Scope, checks and next action

Refreshed latest default histories in 11 selected repositories. Checked XEN
`dev` (`b0f10197589eb1a57cba0ed4337dbd57d5fbcf03`) and KLBF `stable-amd`
(`75022ba0ba6bacafac9bdd28755f10338caf5938`), and metadata from five open-PR
queues. Marvisak was bounded to the most recently updated 100 open PRs, not its
entire queue; KLBF returned 45. This is a focused refresh of the earlier survey,
not another full fork-network census or a review of every pending PR.

Read selected source diffs and compared their mechanisms with our local paths.
Non-mutating `git apply --check` accepted XEN guard/mip patches and rejected the
unadapted upstream null-alias/Vilocity combined patches. The mip commit's
already-present queue cleanup demonstrates why applicability alone does not
justify a whole-commit import. No gameplay test, source build or source mutation
was needed to establish these review findings.

An operation-pattern scan of downloaded source additions found no selected
process-launch/network/registry/file-deletion pattern. Manual review focused on
the small guard/mip paths and the relevant upload/cache code. This is not a
full repository, dependency, build-script, binary or malware-free audit. Before
importing a candidate, review the exact adapted diff, attribution, dependencies,
concurrency, resource lifetime and fallback behavior.

Recommended next action: isolate **XEN guard-lock empty-range skips** first,
with the current graphics/settings unchanged. Run changed-path alias/write and
mapping checks, add counters for skipped calls if needed, then one relevant
short normal-scheduling sample. A driving check is useful only if streaming
notifications exercise it. Keep the mip correction as a separate correctness
commit and the preserved confirmed build available. No FPS increase is claimed.
