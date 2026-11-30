# A memory architecture for this PC

29 November 2026. **Research and design only; no implementation, build, game
launch, preset change or new performance comparison.** Review base Main
`8c2dee7f84bab093489edf6ac6a496edc39dc980`; selected Quality executable source
`c793e15fcac49e71cf6931051e470888f248642d` remains preserved.
Machine: Ryzen 5 7600, Radeon RX 7800 XT 16 GB, 32 GB RAM.

The user asked about a reported 12 GB VRAM / 8 GB RAM split and whether a PC
memory design could replace some of the console compatibility work. This
extends [A4's ownership proposal](base-architecture-roadmap.md), rather than
claiming to invent a new hardware memory system.

## What the research supports

Microsoft lists Series X as 16 GB of GDDR6, with bandwidth regions of 10 GB and
6 GB. These are regions of a shared physical pool, not a 12 GB PC GPU plus an
8 GB CPU pool. [Official Xbox specifications](https://news.xbox.com/en-us/2020/03/16/xbox-series-x-tech/).

On a discrete PC GPU, either processor can access supported memory outside its
local pool through PCIe. The issue is access cost and synchronization, not a
categorical inability to access it. AMD describes three useful upload choices:
stage then copy, GPU reads of system memory, and CPU writes into GPU-upload
memory. The suitable choice depends on access pattern. GPU-upload memory is
write-combined/uncached for CPU access; CPU reads and random updates can be
expensive. It consumes the same local budget as other VRAM resources. SAM/ReBAR
does not provide console-like cached shared RAM. [AMD GPU-upload guidance](https://gpuopen.com/learn/using-d3d12-heap-type-gpu-upload/),
[AMD SAM guidance](https://gpuopen.com/learn/get-the-most-out-of-smart-access-memory/).

Residency and synchronization remain explicit. DXGI exposes a changing process
budget; over-budget behavior is not a useful automatic tiering strategy. Upload
capability must be queried rather than assumed from the product name.
[DXGI budget API](https://learn.microsoft.com/en-us/windows/win32/api/dxgi1_4/nf-dxgi1_4-idxgiadapter3-queryvideomemoryinfo),
[Microsoft resource-heap specification](https://microsoft.github.io/DirectX-Specs/d3d/ResourceHeaps.html).
The older GPU-upload specification still contains preview-era developer-mode
wording; AMD's updated article records retail availability since Agility 1.613.0.
Do not introduce a developer-mode requirement based on that stale sentence.

No verified source for the exact combined **12 GB VRAM + 8 GB total RAM** claim
was established. Related developer discussions concern RHI replacement and
separate placement, alongside speculative comments about suitable hardware.
Their numbers are not local measurements or a validated budget recipe.

## Relevant RHI research, pinned and limited

The first-hand [RHI discussion](https://www.reddit.com/r/FitGirlRepack/comments/1y89gl0/getting_rid_of_unified_memory_post_for_devs/)
links to `cyberclanker/victory-rhi`. The reviewed `gtx970` revision is
`974deee3e5a569c76f03ae9c8bc31e64eae98d9f`. Its
[replacement plan](https://github.com/cyberclanker/victory-rhi/blob/974deee3e5a569c76f03ae9c8bc31e64eae98d9f/docs/rhi-replacement-plan.md)
and minimal dispatch checks show real opt-in descriptor notifications and a
Rust texture tracker. Broader split-memory resource placement remains planned.
The tracker is explicitly not ready to enable, with author-reported white-frame
regression and un-compared checker coverage. That is not a ready-made memory
backend or evidence of improvement on this AMD PC.

Two design lessons are useful: identify resource intent at higher-level API
boundaries, and replace broad detection with complete producer notifications
where every writer is known. Descriptor notifications alone do not solve the
guarded raw-memory path measured in our balcony. Exact-title patch sites,
aliases and every internal writer require coverage; successful checked calls
do not validate omitted cases. No code is imported or enabled.
The scoped report and immutable source links are preserved in
`E:/GTA6-VIctory-Data/reviews/unified-memory-20261129/rhi-review.md`.

## Proposed placement and coherence design

Keep the title's observable memory contract. Choose physical placement and
replication according to proven usage instead of mirroring everything by default.

| Data family, after proving access | Placement policy | Intended reduction |
| --- | --- | --- |
| CPU logic and frequently read CPU metadata | Cached system RAM | Avoid slow CPU reads from mapped VRAM |
| GPU-only compatible textures/targets/buffers | GPU-local VRAM | Avoid CPU mirrors or readback with no consumer |
| CPU-written, GPU-read-only transient buffer slices | Small capability/budget-gated GPU-upload arena, with ordinary upload fallback | Avoid a second staging representation and GPU copy when suitable |
| Both processors modify or read the data, or usage is Unknown | Existing conservative shadow/merge/eager-publication route initially | Preserve correctness while ownership coverage is established |

This is a software policy across separate pools. A GPU-upload arena is optional
placement, not the canonical store and not a second copy of the whole guest heap.
It still crosses PCIe for CPU writes. No global PORT_ALL, forced GPU-upload,
relaxed ReBAR admission or read-from-write-combined-memory conversion is proposed.

```mermaid
flowchart TD
    T[Title allocations, mappings and graphics API use] --> I[Canonical backing identity and alias generations]
    I --> P[Placement policy and whole-process memory budgets]
    P --> R[Cached CPU RAM]
    P --> V[GPU-local resources]
    P --> U[Bounded GPU-upload slices]
    R <--> C[Dirty ranges, ordered transfers, fences and merge baselines]
    V <--> C
    U --> C
    C --> O[Current bytes visible at each required observation]
```

The shared metadata should extend existing Shadow/Card/in-place machinery,
not add another unrelated global submission map. For one compatible buffer
family, record canonical section/page backing, offset, mapping generation and
alias membership. Different handles/virtual addresses can refer to the same
bytes; partial remaps need affected-page generations. Different layout/format
projections may still need separate GPU resources.

Track dirty spans, CPU/GPU producer versions, outstanding fences, recording
leases, pending CPU observations and existing merge baselines. A single latest
version or GPU fence is insufficient when CPU/GPU writes overlap. Preserve
`Card::sent` provenance and both sides' writes through landing; versions describe
content, not synchronization by themselves. Count a backing once while retaining
every live reader/writer, descriptor, queued/recorded use and baseline lease.

Only transfer a span when a consumer needs a newer compatible representation.
Begin with eager CPU publication. Write guards do not detect arbitrary CPU reads;
raw guest loads, HLE/internal readers, kernel copies and asynchronous readers all
require coverage before lazy materialization. Unknown usage keeps today's safe
path. Do not wait in a fault handler while holding locks needed by completion.
Do not promise copy removal from repeated hashes or a completed GPU fence.

## What 12 GB and 8 GB could mean

A roughly 12 GB **total local soft target** is an example to evaluate on a
16 GB card, not a hard partition to install now. Derive admission from the live
DXGI budget and pressure history, with safety margin and hysteresis. Include
textures, targets, FSR buffers, upload arenas, retained recordings, pending
retirement and driver/SDK overhead. Category quotas must fit inside that total;
they are not additive pools outside it. Defer reclamation until every relevant
GPU and CPU lifetime is finished.

An 8 GB ceiling could describe optional CPU mirrors/caches already owned by the
layer. It must never be advertised as total process RAM or allocated up front.
Mandatory guest memory, CPU heaps, merges, driver state, shaders and the OS need
space too. Under RAM pressure, optional caches shrink; mandatory/coherence data
cannot be silently discarded to enforce a cosmetic cap. Separate virtual address
space, commitment, unique backing, working set and residency in accounting.

## Evidence, novelty and practical order

Our current base already has GPU-local buffers, in-place constants, dirty-run
uploads and shadow merges. The registry itself saves no bytes. The opportunity
is broader **proven** projection reuse or shorter completed lifetimes, not
renaming existing paths. The prior scheduling-only fusion had no confirmed FPS
gain; smaller windows and trimming also have preserved tradeoffs/no-gain limits.

The local RX 7800 XT capability/map/readback check supports GPU-upload heaps.
However, the prior bounded scratch test allocated zero GPU-upload bytes in its
street window: admission was refused near 12,106/14,505 MB at the existing 80%
guard. That test does not prove benefit or justify bypassing the guard. A useful
new placement test needs actual headroom and an eligible active family.

The current measured preparation target is still guarded-view synchronization:
the latest scope found 15.031 ms/frame in guard-written flush calls, versus
0.014 ms in failed Windows queries. These are nested worker elapsed timings,
not an exclusive frame budget. [Latest sample and narrower candidate](watch-cost-probe.md).

Recommended progression:

1. Preserve the current publication-sharing candidate as the smallest measured
   mechanism to prototype, with its existing Claims and safety gates.
2. Extend unique-backing/lifetime accounting for one compatible buffer family;
   count duplicate physical bytes, reclaimable bytes and transfer misses.
3. Prove alias/remap/merge ordering with eager publication. Add narrowly useful
   projection reuse or bounded placement only when that family has real coverage.
4. Treat semantic RHI replacement and complete reader interception as separate
   long-term work. Avoid rewriting the entire backend before a bounded family
   demonstrates useful memory/transfer improvement.

Distinguish accounting correctness, memory saved, copies avoided, lower worker
cost, lower preparation latency and normal rendered FPS. Each requires its own
evidence. No 12/8 memory promise, physical UMA equivalence or FPS forecast follows
from this design. No new runtime change accompanies this review.
