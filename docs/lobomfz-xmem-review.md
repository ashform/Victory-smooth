# VIctory-xmem: README and targeted code review

Reviewed 30 November 2026. Upstream:
[lobomfz/VIctory-xmem](https://github.com/lobomfz/VIctory-xmem), main at
`cd811c1b5ce8ddc9854230e293e9d9d2df73b44c` (30 November, 00:49:52 UTC).
Our source: `codex/wb-copy-shapes-20261130` at
`5470174e31f8a57216bc0de560e65d4c59d8e973`.
Machine: Ryzen 5 7600, RX 7800 XT 16 GiB, 32 GiB RAM, native Windows.

Verdict: the fork implements a materially different shared-backing memory
architecture that can remove copy/merge work for admitted buffers. It is a
serious reference, with useful smaller portable candidates. It is not an
established faster or more correct replacement for our Windows build.

## README first

The pinned README describes Linux, patched RADV, Wine/vkd3d-proton and direct
GPU access to title memory. Its only stated performance observation is about
44 FPS at 1080p, Series X, RT off, on a Ryzen 9 5950X / RX 9070 XT / 32 GB /
Arch / Wine 11.22 system, dated 27 November. That is a remote author report,
not a result on our PC or a matched comparison to our 1440p Quality preset.

The latest inspected commit changes RT/address coverage and VRAM placement.
The launcher now defaults `VICTORY_BVH_BUILDER=1` and
`VICTORY_BVH_IN_PLACE=1`; the README's RT-off result must not be attributed to
those defaults. No performance history establishes which individual change
produced the reported rate.

## What the code actually changes

### Shared physical backing across CPU and GPU views

`um.rs` allocates Vulkan memory and exposes a private mapping ABI,
`VkMemoryAliasInfoRADV`. The Mesa patch exports a backing BO as a DMA-BUF,
maps it at the game's CPU address with `mmap(MAP_SHARED | MAP_FIXED)`, and
installs the same BO pages into GPU virtual mirrors. The BO-from-pointer path
recognizes these mappings rather than creating an independent copied buffer.
Aliases here are extra mappings, not necessarily extra copies of the data.

The runtime provides a 4 MiB to 128 GiB title-address domain, 64 KiB logical
page tables, 4 KiB VRAM-coverage accounting, lazy CPU materialization and
batched mapping operations. `um/lazy.rs` tracks bound/real/held/seen states.
The HLE physical-page path binds consecutive compatible runs and reports
mapping changes back into the runtime. Placed shadows skip `update`; shader
writes defer placed-write publication instead of the usual copied-buffer merge.

This goes beyond our normal Shadow/Card plus staging/copy-back path. Our
existing native `inplace.rs` already probes Direct3D heap opening, but records
important Windows constraints: whole/part allocation commitments, cross-adapter
resource restrictions and pages that cannot be freely decommitted/protected
while an imported address heap lives. A C++/Rust change cannot expose this
fork's custom RADV mapping ABI in the stock Windows AMD driver.

The central mechanism belongs in a separate Linux/RADV experiment. A native
Windows implementation would need an independently supported backend and
complete alias/remap/lifetime/synchronization semantics, not a cherry-pick of
`um.rs`. Direct shared backing still has PCIe access costs: RAM-backed memory
can be expensive for GPU reads and VRAM-backed memory for CPU reads.

### A capped RAM/VRAM placement tier

`um.rs` selects CPU-visible coherent VRAM when available. Write-combined
allocations can use it, otherwise they use a host-coherent cached RAM type.
Physical pools may move to VRAM before their first view, according to original
write-combined mapping intent. Original cache intent is a placement hint here,
not evidence that CPU reads are absent.

The fork reserves a fixed 12 GiB of the visible VRAM heap for host resources,
with at least 1 GiB nominally available for title memory. On a fully visible
16 GiB heap that yields about 4 GiB before other constraints. This is not a
measurement of our available budget. Our adaptation must respect actual
adapter-budget pressure, preserve RAM fallback and account for all live tiers;
do not copy the constants or relax the earlier ReBAR admission guard blindly.

### Useful portable differences

| Candidate | Pinned implementation | Comparison and gate for our base |
| --- | --- | --- |
| Small texture-readback resource recycling | texback.rs pools resources up to 1 MiB, charges rounded 64 KiB capacity and retains at most 32 MiB idle. Recycling follows its landing/CPU-write path. | Our texback.rs creates a readback buffer in record() and has no corresponding resource pool. Adapt only pooling, retaining our allocation tickets, GPU completion and CPU-consumer lifetime. Potential allocation-churn improvement; no measured FPS or RAM saving. |
| Bounded shared texture-read scratch | texture.rs keeps at most 64 KiB per-thread scratch for small reads, plus two idle blocks in each power-of-two bin from 128 KiB to 16 MiB; larger reads allocate temporarily. | Our per-thread Vec grows to its largest request and retains it. Their bins bound idle shared retention to about 63.75 MiB, plus TLS/active/large requests. This is not a bound on total process RAM. A useful retention candidate, with lock contention and repeated large-allocation costs to check. |
| Direct packed-format texture copy | texture.rs sends R32_UINT/R32_SINT and RGB9E5 reinterpretation through direct CopyTextureRegion after matching footprint geometry; other cases retain the buffer bridge. It also keys cached alias data by source-resource identity. | Our alias path already stays on the GPU but always bridges through a buffer. A narrow direct-copy path could remove an intermediate resource/copy. Preserve format legality, layout, source identity, mip/slice and state ordering; validate bytes on native AMD before gameplay. This is not GPU detiling. |
| Mapping-run batching | HLE xmem/bind.rs groups contiguous mappings from the same backing section with compatible operations. | We already have physical-section caps, run batching and scatter handling. Their direct-driver binding backend differs; the mere presence of grouping is not a new gain. |
| Pipeline preparation | Setup/run orchestration prewarms pipelines. | We already warmed the relevant cache; recent samples show no pipeline-compilation wait. Not an explanation for additional steady-state FPS here. |

The 32 MiB readback cap counts idle resources, not buffers currently being used
by the GPU or CPU. Returning a resource earlier would introduce corruption.
Do not import its changed readback scheduling/deduplication with the pool as one
feature. Our completion and invalidation rules must remain explicit.

## Claims and compatibility limits

- The source retains CPU texture detiling, hash/staging work and water-texture
  readbacks. The README's broad no-copy description fits the intended direct
  buffer path, not every texture or every allocation.
- `Shadow::gpu_writes` warns that shader writes outside unified memory do not
  reach title memory. This is an important coverage requirement, not a complete
  legacy buffer-copy-back fallback. No such failure was reproduced locally.
- Startup probes require the custom mapping behavior. `um::require` exits if
  the driver interface is absent. Building an EXE alone does not make this
  architecture usable with native Windows D3D12.
- The RADV patch tracks deferred L2 cache work and requests writeback at selected
  command-buffer/access boundaries. Hardware-generation/coherency and multi-queue behavior need
  separate validation on the 7800 XT. Do not translate this into removing
  application D3D12 barriers or CPU-visibility waits.
- Wine's mapped-view tree patch changes Wine internals. It is not a Windows
  memory-manager optimization we can import. Setup may skip that patch for
  Proton or newer Wine, so it cannot automatically explain the README result.
- The vkd3d patch removes a ReBAR prerequisite from its large descriptor-heap
  exposure condition. It does not implement shared title-memory mapping by
  itself. Native D3D12 descriptor limits still come from our actual device.

For packed texture copying, consult Microsoft's
[CopyTextureRegion rules](https://learn.microsoft.com/en-us/windows/win32/api/d3d12/nf-d3d12-id3d12graphicscommandlist-copytextureregion)
and [RGB9E5 design context](https://microsoft.github.io/DirectX-Specs/d3d/D3D12R9G9B9E5Format.html).
This review does not label the inspected reinterpretation illegal, and does not
substitute a Wine/Vulkan result for a native byte-correctness check.

## Setup and source-review scope

README was read before the implementation. Twenty-eight pinned text snapshots
and commit metadata are saved under
`E:/GTA6-VIctory-Data/reviews/lobomfz-xmem-20261130`; the manifest distinguishes
selected sections inspected from cached follow-up files. This is not a review
of every file or every line of the fork.

Setup references Mesa tag `mesa-26.3.1` and vkd3d commit
`71cae091b06571e51446cf2a937f0b04c237c04d`; Wine's version is selected from the
runtime. The tag's resolved Mesa commit and dependency source trees were not
fetched. Several downloaded binaries have expected SHA256 checks, while Python
build packages are installed without version pins. Optional FSR4 setup includes
a third-party hosted driver DLL. None of those dependencies was installed,
downloaded or authenticated in this review.

No obvious credential exfiltration or unrelated persistence was identified in
the selected setup/launcher/driver paths. This is not a whole-repository or
dependency security certification. The launcher can request GPU power-control
changes through sudo and terminates its wineserver on exit. It must not be
reused to interrupt an existing game. No foreign script, hook, binary or build
command was run.

## Local decision and evidence

Keep our confirmed build and saves. Preserve the direct shared-backing design
as a substantial Linux-backend reference. For our Windows branch, the bounded
readback pool and shared scratch buffers are the clearest contained candidates;
the packed-format copy is a separate graphics/copy candidate. Review-time code
differences do not prove a local memory saving or FPS increase.

Relevant saved evidence: BALCONY-WATCH-COST-20261129,
STREET-TIERED-RANGE-EPOCHS-20261129, STREET-QUALITY-FULLSCREEN-20261129 and
STREET-REBAR-ON-20261129. No new capture, CPU benchmark, visual report, allocation
measurement or gameplay FPS comparison was performed. The next already-measured
performance gate remains independent publication-only guard sharing; these
portable allocation candidates do not supersede it without cost/coverage data.
Documentation-only checks suffice. The game remains closed, and source recovery
for this review is `5470174e31f8a57216bc0de560e65d4c59d8e973`.
