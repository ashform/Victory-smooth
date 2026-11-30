# GDKX reference review — 2026-11-30

Verdict: study the relevant Xbox documentation and public samples as references
for our API contracts. Installing the full SDK is not required for this review
or for the layer's current build. No runtime code was changed or imported.

## What was read

The official GDK README at revision
`d773744074fb757ef27b2356c9aef5497b14623b`, Microsoft's GDK/GDKX introduction,
the simplified Xbox SDK layout, and selected public Xbox-GDK-Samples sources at
`b1e77b6ac10f95b07296025fda171ca2ddc42dbe` were reviewed. The latter includes
DirectXTK12 GraphicsMemory/LinearAllocator, the DirectXTex Xbox texture helper
and the DirectStorage fence example. Pinned source snapshots and hashes are in
`E:/GTA6-VIctory-Data/reviews/gdkx-public-docs-20261130`.

The GDK is the common base; GDKX supplies console extensions and associated
tools, including Xbox graphics/compiler components. The public overview
describes the Xbox API subset, D3D12.x and separate Game OS memory accounting.
It does not specify a PC RAM/VRAM split. Each game's Game OS/SDK version matters;
we have not established the exact SDK version of this executable.

## Useful findings and local connections

1. **Allocation intent and address-backed resources.** The public texture helper
   requests a particular graphics/cache/access class and 64 KiB alignment, fills
   the graphics allocation, and passes its address to `CreatePlacedResourceX`.
   This is a concrete console-side example relevant to `xmem.rs`, `inplace.rs`,
   `port.rs`, and texture translation. It does not prove that all Xbox allocations
   have those properties or that any GTA allocation is safe to reuse.
2. **Reuse requires lifetime completion.** DirectXTK12 retires allocation pages
   after reference ownership allows retirement and an associated queue fence
   completes. This supports the lifetime discipline already used by our upload
   pool/Host completion path. It does not establish byte equality or authorize
   skipping an authoritative GPU overwrite. Replacing our allocator with this
   sample is not an identified performance fix.
3. **Platform wait behavior can differ.** The DirectStorage example describes
   console-specific wait costs and recommends a status-array alternative in
   some cases. This is a reason to verify semantics, not to import spinning
   waits onto a six-core PC or infer a measured bottleneck in our layer.

Our HLE preserves address/page constraints and records some original allocation
protection information, while translating console access/cache attributes into
host-compatible memory. The sample makes auditing that intent worthwhile.
It does not supply the missing exact bitfield, aliasing, coherency or lifetime
contracts needed to change this translation safely.

## Access and evidence limits

The detailed `XMemAlloc` and console Memory Overview links returned developer
authorization pages. The D3D12.x reference link returned an unavailable route.
Their detailed contracts were **not read**. GDKX downloads and secure material
require the relevant Microsoft developer access. No full SDK was installed.

Public samples are examples rather than a complete console specification.
Documentation does not reveal this game's engine ownership, all shader writes,
or which repeated copies are redundant. No memory saving or FPS gain follows
from reading these sources. The prior measured reuse blockers remain unresolved.

## Priority for our machine and next work

For Ryzen 5 7600, RX 7800 XT 16 GiB and 32 GiB RAM, first audit allocation
attributes, physical-page mapping/alias lifetimes and CPU/GPU synchronization
against the relevant version's contracts. Relate those findings to one bounded
source/mapping and CPU-WB-staging certificate. Keep every authoritative GPU
upload and the current fallback until that certificate is complete.

Console allocation classes cannot be copied blindly to discrete PC memory:
CPU-readable staging and GPU-local data have different access costs. Use our
measured budgets and traffic; do not impose a speculative 12 GiB/8 GiB split,
move every buffer into shared host memory, or infer performance from another
GPU. Shader layout/format documentation is a separate graphics-correctness
priority. Packaging, publishing and store integration are lower priority for
the present memory investigation.

## Primary references

- [GDK README, pinned revision](https://github.com/microsoft/GDK/blob/d773744074fb757ef27b2356c9aef5497b14623b/README.MD)
- [GDK programming and memory-model overview](https://learn.microsoft.com/en-us/gaming/gdk/docs/gdk-dev/intro/introduction?view=gdk-2604)
- [GDKX header/library layout](https://learn.microsoft.com/en-us/gaming/gdk/docs/gdk-dev/console-dev/overviews/gdkx-new-layout?view=gdk-2610)
- [XMemAlloc access boundary](https://learn.microsoft.com/en-us/gaming/gdk/docs/reference/system/xmem/functions/xmemalloc?view=gdk-2604)
- [Console memory-overview access boundary](https://learn.microsoft.com/en-us/gaming/gdk/docs/features/console/memory/system-memory-overview?view=gdk-2604)
- [LinearAllocator, pinned sample](https://github.com/microsoft/Xbox-GDK-Samples/blob/b1e77b6ac10f95b07296025fda171ca2ddc42dbe/Kits/DirectXTK12/Src/LinearAllocator.cpp)
- [Xbox texture helper, pinned sample](https://github.com/microsoft/Xbox-GDK-Samples/blob/b1e77b6ac10f95b07296025fda171ca2ddc42dbe/Kits/DirectXTex/DirectXTexXboxD3D12X.cpp)
- [DirectStorage fence example, pinned sample](https://github.com/microsoft/Xbox-GDK-Samples/blob/b1e77b6ac10f95b07296025fda171ca2ddc42dbe/Samples/System/SimpleDirectStorageCombo/SampleImplementations/FenceBatch.cpp)
