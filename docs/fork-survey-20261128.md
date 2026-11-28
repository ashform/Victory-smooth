# Public VIctory fork survey, 28 November 2026

This is a candidate survey for Ryzen 5 7600, RX 7800 XT 16 GB and 32 GB RAM,
running native 2560x1440 Series X with the confirmed HUD/tree fixes. It is not
a ranking of whole builds or a claim that every fork was audited.

GitHub reported 2,456 forks for Marvisak/VIctory. Twenty-five network API pages
returned 2,130 unique public repositories. A separate recent-repository search
expanded the union to **2,227**. Eighteen repositories received README and recent
commit triage; eight selected commits received diff/source inspection, with
additional targeted head files. New timestamps and copied READMEs do not prove
new implementations. Metadata, exact SHAs, downloaded paths and source hashes
are in `E:/GTA6-VIctory-Data/reviews/fork-survey-20261128`.

## Most useful next candidates

1. **[XaviFortes/VIctory-RDNA](https://github.com/XaviFortes/VIctory-RDNA)**,
   `4e3a4d2a2c8b47c1c7355d7847def528a506af28`: batch CPU descriptor snapshot
   copies and retain resource references in 32-slot lock groups. Our list heap
   has per-slot retained-reference locks; this is a plausible reduction in
   high-draw CPU work. Start with copy/reference batching alone, retaining exact
   raw-twin descriptors, slot bounds and completed-fence retirement. The same
   commit's SRV memo needs separate invalidation tests for remapping, host-copy
   eviction, record reuse and resource lifetime. Do not initially adopt its
   higher in-flight cap or asynchronous release thread on our 32 GB machine.
   These descriptor snapshots are **not** the buffer snapshots measured at
   about 8.5 ms/frame in our previous run. The author reports a large heavy-scene
   gain, but their long-run README also reports later degradation. Their RX
   7900 XT, 64 GB RAM and 4K workload do not establish our gain.

2. **[Biskwit/VIctory-reloaded](https://github.com/Biskwit/VIctory-reloaded)**,
   head `2ccbf0286606f68e92583156b1629b65ee343266`: large XMemAllocDefault
   allocations use MEM_WRITE_WATCH reservations instead of an untracked host
   heap. Their example avoids repeatedly copying a 21 MB block whole. Our HLE
   does not have `VICTORY_XMEM_WATCHED`; first instrument whether large untracked
   allocations materially contribute to our snapshot cost, then test a bounded
   port with alignment/header/free symmetry and remap notifications. The
   single-view write-fault fast path (`VICTORY_FAULT_FAST`) is another candidate,
   but requires alias publication, mapping races and guard-fault tests; it is
   not an ordinary allocator replacement. Their i9/4090/64 GB results differ
   from our hardware. Importantly, commit
   [`2ddf804fad29127acd6b3bc2a6bcf8cdd37cd74f`](https://github.com/Biskwit/VIctory-reloaded/commit/2ddf804fad29127acd6b3bc2a6bcf8cdd37cd74f)
   restored a wait after a shortcut greatly increased stale up-copy warnings.
   Do not port sender concurrency or removed dependency waits wholesale.

3. **[JMAN730/project-flamingo](https://github.com/JMAN730/project-flamingo)**,
   `1a7aa791600143da61af6bd7f5be8219982f9d31` (head
   `ee0c171238836d18c710d66ef8fcf44f83d2f66e`): optional demand-driven readback
   (`VICTORY_LAZY_BACK`). Repeated GPU writes need no DMA until the CPU or an
   internal reader actually needs the bytes. Potentially relevant to copy-back
   costs, but a much larger integration involving faults, every alias, queue
   watermarks, internal reads, remap/free, exception cleanup and ReadFile.
   Multiple review rounds fixed correctness defects. Our base lacks its relay
   structure; assess the whole final dependency chain before a separate port.
   No measured RX 7800 XT benefit here.

4. **[enthonyaraujo/VIctory-Lite](https://github.com/enthonyaraujo/VIctory-Lite)**,
   `ae76423b3a0ccbebdefdb52c2fe880407c55d4f4`: reserved textures bypass the
   placed texture pool, and mip recheck spans clamp to the actually viewed
   range. The patch also adds substantial diagnostics. These are specific
   correctness candidates, not proof of a generally smaller memory footprint.
   Check our streamed-mip/pool policy and reproduce a matching artifact first.

5. **[ToLIManl/VIctory-Hydra](https://github.com/ToLIManl/VIctory-Hydra)**,
   head `85e7e07d8626650cc5dda6e6b3e3c0838f948f0f`: per-pass GPU profiling
   could help distinguish translation work from GPU passes. Commits
   `a7bfab09ce9d7d8eac855f08c1867467c96fd809` and
   `ecbd78be7a59206da20f514339514dac78d65ba0` also include scoped synchronization,
   tiled GI, VRS, LOD/culling and shader changes. Review each independently.
   Their RTX 3060/5600X Series S 720p tests with 0.667 render scale and quality
   knobs are not a native-1440p Series-X FPS comparison. BVH/pass skipping and
   aggressive LOD/VRS settings are not quality-neutral fixes.

## Other repositories triaged

| Repository and pinned head | Best reference / disposition |
| --- | --- |
| trustno1-coder/VIctory-NVIDIA `f4608f0c5d139e0da4f9a47ecfd4be833d264a39` | Continues useful memory-stack integration. Recent `63b902fe1720a5188ee79d94a88c8de0470f6349` primarily changes launch/menu defaults and Series S resolution; it is not a new allocator algorithm. Several older ideas already have isolated branches here. |
| DexNom/VIctory `4ad869278a348826516e9c3255ff3fd5a947c7c7` | Shader/texture visual correctness reference; recent commits mostly documentation/renaming. A large shader replacement needs a reproducible remaining artifact. |
| PastiiJay/klbf-lab main `82fc9e28326d0ad51aeafac3f7b4b3b0c3d26a20` | Active stable-amd is `6d4f3ef53f46eb2f6dfa8108fc2658bd7646c088`. Recent mapping-hook repair and benchmark-environment isolation are useful correctness references. Our mapping guard already installs the handler; don't duplicate a differently named fix. Adjacent-refresh code was already adapted and tested without a meaningful FPS gain. |
| crossducking/RAZDA4A-XEN `0741bedd95c6ec12afed1ae672e1afb8a5bb133c` | Same dev source as the prior full memory review. Completed-list reuse, shared preludes and pool packing remain candidates; recent main documentation is not new memory code. Tree repair already accepted here. |
| TaynanGT/Vice-Tay `fe7c6e52198f2070805ffafc4e55a7163291bad0` | Real partitioned DSP convolution with arithmetic tests is relevant to the old missing-phone-voice report; needs its own audio reproduction and CPU-cost check, not an FPS claim. Development is paused. |
| pandolfipedro/VIctory-NVIDIA-Lite `401a4d5efef970c280947f92d5045b80dad1e2a1` | Low-memory defaults advertised, but README duplicates another fork's hardware/results. Do not count those as independent measurements or apply 8 GB/16 GB settings to this PC. |
| computermakemegta6/VIctory-BigCheese `1ab75974ff1d74d4575087d6c83ba2dd9ef12580` | 16 GB-oriented presets and pressure/retry handling; Series S tree guidance isn't evidence of a new Series X tree fix. |
| voidopcode/vilocity `970adc17b29fd8098906b529fdbff10807243fdd` | Packed underwater-transmittance correction is a visual lead. Different engine structure and extensive inherited fixes; assess a specific shader patch only. |
| rorodev6/victory-megafork-amd `8e0002e38bec1120ed758741d84fe0648fb386cc` | AMD integration/documentation reference; recent activity does not demonstrate a new measured optimization. |
| Fayberr/Victory-United `7466d895e2fe8eb9cd2a11fb75c9c2a3e3514cd3` | Opt-in integration catalog. Texture-size limits explicitly trade quality for memory; many switches are off by default. |
| 101Leafy/victory-leafy `9a8a028c6444ab63baec990129ee4d666993c277` | Smaller upstream PR collection; optional eviction and ongoing test maintenance, not a validated replacement base. |
| DoubleGhosty/cool_fox `42b95b990f2dd05c34cf174f35b81df07a714cd7` | Already tried here: loading instability and roughly 5 FPS led to rollback. Review individual rescue/fingerprint patches only. |
| louketa/foxhound `707c256ca5f445fea76e9853fff33e6700297fb2` | Reverted mimalloc after measured copying slowdown on i5-12400F/RTX 3080. Useful negative evidence against assuming allocator swaps improve frames. |

## Review limits and adoption order

Seventy-three downloaded source files received an operation-pattern inventory,
with manual interpretation of selected memory/descriptor paths and matches.
Expected matches included title audio/file tests, shader compiler test helpers,
Windows/Wine procedure lookup and NVIDIA SDK/launcher helpers. No downloaded
source, helper or prebuilt binary was executed or imported into our bundle.
This is not a dependency/build-script/binary audit or a malware-free claim.
Before adopting a patch, review its exact added lines and dependency closure,
licensing/attribution, failure paths and effects on our APIs.

First finish the requested combined-branch comparison. Then use the logs to
choose descriptor batching or large-unwatched-allocation work as one isolated
experiment. Consider DSP separately for audio. Lazy readback and broad GPU
changes need deeper correctness review and stronger measurement. Keep the
confirmed baseline and original saves. Record failed assumptions and measured
outcomes in `patch-experiments.json`; never substitute another machine's memory
or frame-generation numbers for our native frames.
