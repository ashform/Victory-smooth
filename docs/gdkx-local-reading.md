# Local GDKX reading and implications for VIctory

Reviewed 30 November 2026 for Ryzen 5 7600 (6 cores / 12 threads), Radeon
RX 7800 XT 16 GiB VRAM and 32 GiB RAM. Source checkout:
`codex/wb-copy-shapes-20261130`, review base
`39062897ed0b98805a2fcfed58fa2f04fbfcb0b2`.

This is a reference review and a source-comment correction. No runtime behavior,
launch setting, executable or save changed. There is no new FPS, allocation,
working-set or visual result from this review.

## What is readable now

The supplied folder is
`D:/JDdownloader/Xbox-DEV-2026-10-Microsoft-GDKX-10.0.26100.9661/Files`.
The Markdown documentation is already extracted. Its completed archive,
`2026.10-GDKX-MarkdownDocsOnly.ZIP`, is 557,447,967 bytes with 9,041 entries.
SHA256: `936efc221cd41844ab78f6723843b3053349f79346e0643c1aa828ce2473ef70`.

Twenty relevant text references are preserved under
`E:/GTA6-VIctory-Data/reviews/gdkx-local-docs-20261130/readings`.
Each selected entry passed its ZIP CRC and matched the loose extracted file.
The archive was stable during hashing. The individual hashes, original paths
and reading scopes are in
[reading-index.json](E:/GTA6-VIctory-Data/reviews/gdkx-local-docs-20261130/reading-index.json).
This verifies consistency of the local copies, not publisher authenticity.

The build-systems archive still had a `.part` suffix when inspected. No partial
archive, installer, bundled executable or setup script was run or extracted.
No SDK installation is needed for this reading. Eighteen references received
targeted section review; the D3D12X differences document and DirectStorage
white paper are cached for follow-up, not fully reviewed. This is not a review
of every file in the SDK.

The folder identifies an October 2026 GDKX package, but individual documents
include older revision dates. The game's exact SDK/GameOS version has not been
established. Series X|S guidance takes priority here; Xbox One ESRAM material
does not describe the memory architecture of our current Series X run.

## Findings connected to our base

### Allocation intent helps classification, not ownership proof

The graphics-memory overview and XALLOC_ATTRIBUTES distinguish CPU protection,
GPU protection, CPU cache policy and memory type. GPU read-only does not mean
CPU read-only. CPU write-combined or uncached memory may still be read by the
CPU. Allocator IDs and object types classify allocations; they do not prove
that a later CPU reader or GPU writer cannot exist.

Our [XMemVirtualAlloc](D:/GTA6-xbox/crates/victory-hle/src/modules/xmem.rs:87)
normalizes console protection/cache bits for host memory. That can be an
intentional PC implementation choice. Preserve the original guest request
separately before using it for policy. The misleading comment in
`note_protection` has been corrected; the logging and allocation behavior are
unchanged. Its cumulative log is not a complete lifetime or content tracker.

For the tiered manager, intent is one input alongside physical identity,
allocation generation, aliases, CPU/GPU writers, protection changes, content
versions and completion. It cannot replace those checks or justify skipping
readback. Do not pass console flags straight to Windows or force a 12 GiB VRAM /
8 GiB RAM split from console memory-partition terminology.

### XMemVirtualQuery currently reports simplified metadata

The query contract returns guest allocation flags, tags, protection and state,
including page-size/write-watch information. Region boundaries must reflect
attribute changes. Our query deliberately reports GRAPHICS for every committed
region, zero tags and host VirtualQuery fields. Host protection can also reflect
temporary VIctory watch guards, rather than the original guest request.

A future metadata overlay must preserve original intent through allocation,
free, remap, alias and protection changes, and split RegionSize at guest
attribute boundaries. Merely changing the flags field on a coalesced host
region would be incomplete. Keep the current game-visible shortcut until its
actual callers/version and replacement behavior are validated. This is a
confirmed API-coverage gap, not an identified cause of low FPS or bad shading.

### Aliases and 2 MiB guest mappings need distinct treatment

The physical-mapping contract allows several VAs for the same physical pages.
Their cache attributes must agree, while access protections may differ. Null
mapping input unmaps backing while preserving the reservation. Tracking writes
at only one VA is therefore insufficient for content-reuse decisions.

Physical allocation returns 64 KiB page identifiers, including when allocated
as 2 MiB clusters. Mapping into a 2 MiB reservation uses cluster-first page-array
entries, with count units different from a 64 KiB reservation. Allocation can
also return fewer pages than requested; the returned count matters.

Local mapping currently uses `n * 64 KiB`. The reservation placeholder path
recognizes the 64 KiB case, and physical-allocation flags are logged without
full cluster validation. These are gaps relative to this document version;
actual title use of the missing modes remains unproven. Our accepted 2 MiB
*host backing-section cap*, which reduced streaming stalls, is a different
mechanism and does not establish complete 2 MiB *guest API* support.

Scatter mapping recommends grouping nearby mappings for performance. Our base
already batches mapping runs. Any future adjustment must preserve duplicate
destination semantics, unmapping and alias lifetime behavior.

### Completion and memory visibility are separate

The Series X|S synchronization guide distinguishes execution order/completion
from cache visibility. A completion signal alone is not a general certificate
that every relevant cache has published current contents. GPU caches also have
different coherency rules.

On the 7800 XT, express the required dependencies with host D3D12 barriers,
queue fences and the layer's CPU-publication rules. Console cache packets are
not literal host instructions. Preserve authoritative uploads and eager
publication while reducing bookkeeping. An upload receipt or queue signal
alone does not establish safe reuse of guest source bytes or CPU staging.

### Allocator callbacks must not perform GPU migration

The XMemAlloc callback contract prohibits calling the D3D12 driver or doing a
final Release of its objects from the callback, because driver activity may
re-enter allocation. This constrains the tiered-manager design: callbacks can
record bounded metadata; GPU allocation, migration and final retirement belong
outside allocator callbacks and fault/lock-critical paths. No current callback
recursion bug was established in this review.

### Write watch and hysteresis have limited roles

XMem write-watch APIs concern CPU writes. PIX capture can suspend tracking;
an error cannot be interpreted as a clean allocation. Resume requires restoring
a valid tracking baseline. No current title import or PIX-triggered defect was
established. These APIs do not cover the measured guarded-view population by
themselves, or establish GPU ownership.

Allocation hysteresis controls retained heap backing by class. It is not a
total-RAM budget or proof that trimming improves FPS. Preserve the earlier local
trimming results and distinguish retained capacity, commitment and residency.

### Texture layouts and storage are useful follow-up references

The Series X|S texture document describes mip order, arrays versus volumes,
separate planes, alignment and tiled blocks. Equal 64 KiB sizes do not imply
equal host texture layouts. This supplies a correctness reference for a
reproducible detile/view artifact; no matching layout bug has been established,
and the full swizzle tables were not reviewed.

The DirectStorage overview explains queued reads, decompression, swizzling and
destination placement on Series X|S. A future local audit can check redundant
staging and completion after all destination writes. Console throughput and
hardware decompression do not establish PC throughput. Do not increase workers
on the six-core 7600 or replace I/O paths without a measured local target.

## Implementation priorities

| Priority | Work | Evidence gate |
| --- | --- | --- |
| Next measured performance candidate | Independent, default-off publication-only guard sharing with existing ordered Claims. Preserve legacy fault/protection/planning and eager uploads. | Use the existing guarded-view watch-cost evidence; check alias/remap/address-reuse, overlapping holders and progress, then one short normal gameplay comparison. Do not repeat the old coupled P6 test. |
| Tiered-memory prerequisite | Retain original guest allocation intent with physical identity and range/lifetime epochs. Defer GPU work outside callbacks. | Metadata does not change placement until all relevant writers/readers and visibility are covered. A useful allocation class and bounded reuse coverage still need proof. |
| Compatibility backlog | Query-region metadata and complete 2 MiB guest reservation/cluster semantics. | Establish actual title calls and SDK expectations first; validate API behavior separately from FPS. |
| Symptom-dependent graphics | Compare a captured bad resource with Series X|S plane/mip/layout rules. | A reproducible artifact and exact resource/layout are needed; do not rewrite every texture path from the documentation alone. |
| Later storage work | Audit redundant staging and destination completion. | Capture a local I/O/decompression/staging bottleneck first. |

The GDKX reading strengthens these contracts; it does not overturn the prior
copy census. The supported ordinary WB copy traffic had zero measured
large-mismatch coverage for the selective-vector niche. CPU staging reuse and
GPU readback avoidance remain separate, unproven opportunities.

## Recovery and reading records

Normal Quality remains source `c793e15fcac49e71cf6931051e470888f248642d`, executable
`D:/GTA6-VIctory-Builds/quality-1440p-fullscreen-c793e15fcac4-20261129-165412/victory.exe`,
SHA256 `9060373B3E6C247744D566B511749D70EAEE3F5B79380C7EECBE863676A6BAE0`.
The game remains closed. Existing save/restoration manifests are unchanged.
This review's pre-edit source recovery is
`39062897ed0b98805a2fcfed58fa2f04fbfcb0b2`.

The E: reading folder holds a copy of these notes, the reference snapshots,
`reading-index.json` and `result.json`. The experiment ledger and bottleneck
catalog classify this as reference-only. No build or gameplay rerun is needed
for documentation and comment-only changes.
