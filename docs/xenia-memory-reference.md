# Xenia shared-memory reference for our base

Reviewed 30 November 2026. Local review base:
`codex/wb-copy-shapes-20261130` at
`d0add3891297423224cb53d57d40b85d3e64c053`.
Machine: Ryzen 5 7600 / RX 7800 XT 16 GiB / 32 GiB RAM.

Recommendation: use Xenia's invariants and selected algorithms as references.
Do not replace our memory stack or disable readbacks wholesale. No runtime code
was imported, and no build, preset, save or executable changed in this review.

## Sources and scope

Primary source: [xenia-project/xenia](https://github.com/xenia-project/xenia),
pinned to `95a5c3ee250f80c3b9d139658649d9ffb6db3eec`
(master head returned during review; commit dated 18 February 2026).
This does not establish the behavior of every Canary branch or other fork.

Six text snapshots, including LICENSE, are preserved at
`E:/GTA6-VIctory-Data/reviews/xenia-memory-reference-20261130/source`.
`source-manifest.json` records exact URLs, revision, sizes, SHA256 and the
targeted sections reviewed. No downloaded source, script or binary was executed.
This is a targeted architecture review, not a whole-project security audit.
Xenia's BSD 3-clause license and per-file notices must be retained if code is
adapted later; this review copies no implementation into our source.

The developers' [2021 architecture article](https://xenia.jp/updates/2021/04/27/leaving-no-pixel-behind-new-render-target-cache-3x3-resolution-scaling.html)
supplies historical context, including GPU texture conversion. Its readback
limitations are historical; the pinned D3D12 source below is the basis for the
current, narrowly scoped readback finding.

## Mechanisms and local applicability

| Mechanism | Inspected Xenia behavior | Our base and decision |
| --- | --- | --- |
| Persistent physical-address GPU backing | A 512 MiB shared-memory buffer represents guest physical memory. D3D12 can allocate its backing sparsely with tiled resources. | Our Shadow/Card paths already keep persistent GPU buffer copies. Borrow bounded physical backing identities and validity semantics; do not allocate a resident mirror of the game's entire multi-GiB address space. |
| Demand-driven dirty uploads | RequestRange scans page-validity bitsets, coalesces invalid runs and returns immediately if no upload is required. UploadRanges uses pooled staging and CopyBufferRegion. | We already have write watch, guarded views, journal epochs, changed ranges and upload staging. Bitset extraction and batching are references, not a newly discovered missing feature or automatic FPS improvement. |
| GPU-written authority | RangeWrittenByGpu marks pages valid/GPU-written and invalidates dependent views. RequestRange is required before partial-page GPU writes so untouched bytes remain initialized. | Use explicit GPU-written/content versions as a tiered-manager design reference. Our CPU/GPU merges, aliases and pending flights need stronger lifetime/range evidence before copying or publication can be skipped. |
| Amortized CPU fault handling | MemoryInvalidationCallback can widen invalidation to a 64-page group, up to 256 KiB with 4 KiB pages, but clips it around other GPU-written pages. | Useful tradeoff: fewer faults versus extra uploads. Our 64 KiB blocks, physical aliases, journal publication and GPU-write merges differ. Do not copy the 256 KiB constant or alter fault handling without a fault-cost/coverage hypothesis. |
| GPU texture conversion | The historical architecture loads tiled guest texture data from the GPU shadow and converts it on the GPU; texture-cache declarations retain invalidation and conversion responsibilities. | Our texture.rs detile path writes linear CPU staging. A bounded GPU-conversion prototype could avoid CPU detiling for suitable resources, but texture-phase cost and resource coverage are unmeasured here. Backend shader kernels were not inspected/imported. |
| Conditional CPU readbacks | The inspected D3D12 backend defaults d3d12_readback_memexport and d3d12_readback_resolve to false. Enabling either path introduces queue-completion waits before copying results to guest CPU memory. | This is not transparent, universally correct lazy readback. Some games need those results. No readback setting or CPU-visibility rule is changed in our build. |

Xenia still issues CPU-to-GPU copies and D3D12 barriers. It reduces redundant
work and keeps useful data on the GPU; it does not turn PCIe into physically
unified memory or eliminate its bandwidth/latency costs.

## Exact source anchors

- [Shared-memory contracts](https://github.com/xenia-project/xenia/blob/95a5c3ee250f80c3b9d139658649d9ffb6db3eec/src/xenia/gpu/shared_memory.h#L76): demand uploads, partial-write preservation and GPU-written ranges.
- [Validity bitsets](https://github.com/xenia-project/xenia/blob/95a5c3ee250f80c3b9d139658649d9ffb6db3eec/src/xenia/gpu/shared_memory.h#L192): valid and GPU-written page states.
- [Demand-range planner](https://github.com/xenia-project/xenia/blob/95a5c3ee250f80c3b9d139658649d9ffb6db3eec/src/xenia/gpu/shared_memory.cc#L339) and [bounded invalidation](https://github.com/xenia-project/xenia/blob/95a5c3ee250f80c3b9d139658649d9ffb6db3eec/src/xenia/gpu/shared_memory.cc#L424).
- [Pooled uploads](https://github.com/xenia-project/xenia/blob/95a5c3ee250f80c3b9d139658649d9ffb6db3eec/src/xenia/gpu/d3d12/d3d12_shared_memory.cc#L318).
- [Readback defaults](https://github.com/xenia-project/xenia/blob/95a5c3ee250f80c3b9d139658649d9ffb6db3eec/src/xenia/gpu/d3d12/d3d12_command_processor.cc#L36), [memory-export readback](https://github.com/xenia-project/xenia/blob/95a5c3ee250f80c3b9d139658649d9ffb6db3eec/src/xenia/gpu/d3d12/d3d12_command_processor.cc#L2422) and [resolve readback](https://github.com/xenia-project/xenia/blob/95a5c3ee250f80c3b9d139658649d9ffb6db3eec/src/xenia/gpu/d3d12/d3d12_command_processor.cc#L2507).

Local counterparts:
[Shadow/Card](D:/GTA6-xbox/crates/victory-gpu/src/shadow.rs:112),
[watch journal](D:/GTA6-xbox/crates/victory-gpu/src/watch.rs:1270),
[guard publication](D:/GTA6-xbox/crates/victory-gpu/src/watch.rs:2009),
[CPU detiling](D:/GTA6-xbox/crates/victory-gpu/src/texture.rs:1522) and
[optional sparse mip backing](D:/GTA6-xbox/crates/victory-gpu/src/tiles.rs:1).
Sparse mips already exist locally, off by default, and are not the same resource
policy as Xenia's sparse physical-memory buffer.

## Ranking against saved measurements

1. Retain the independent publication-only shared-GUARDS/ordered-Claims proposal
   as the next measured candidate. BALCONY-WATCH-COST-20261129 identifies guarded
   refresh/synchronization work. Keep legacy fault/protection/planning and eager
   uploads. Xenia does not justify re-enabling the old coupled P6 experiment.
2. Extend the tiered-manager design with bounded physical backing identities,
   content validity and GPU-writer ranges. STREET-TIERED-RANGE-EPOCHS-20261129
   still leaves exact source/staging reuse unproven. Preserve aliases, remap and
   address-reuse epochs, partial writes, queue ordering and CPU readers before
   considering less readback or shared GPU backing across projections.
3. Keep GPU-native texture conversion as a separately gated candidate. First
   attribute actual texture detile/staging time in an existing relevant scene;
   only then choose a bounded layout/mip/format class. Xbox 360 tiling/endianness
   shaders do not implement Series X|S layouts. GDKX layout contracts remain the
   local correctness reference. No large new mirror should consume scarce VRAM.
4. Fault widening requires new evidence of costly repeated faults; it is not a
   substitute for publication work. The prior adjacent-refresh experiment at
   791bbc1fd9b83f2bd21e997f00ac7ae01a73e792 merged about 750 steps/frame but
   measured 11.95 versus 12.06 FPS without a meaningful gain. That was a different
   mechanism; neither its result nor Xenia's old machine-specific figures prove
   a benefit from wider fault invalidation here.

The 7800 XT's 16 GiB VRAM and existing budget pressure argue for bounded sparse
metadata/backing, not a larger always-resident duplicate. The six-core CPU favors
amortizing proven work; additional threads, locks or per-access metadata can
erase savings. There is no new CPU benchmark, memory saving, visual report,
gameplay capture or FPS result from this review. PCIe saturation and a 30 FPS
outcome remain unproven. Normal Quality and its saves remain preserved, with
the game left closed.
