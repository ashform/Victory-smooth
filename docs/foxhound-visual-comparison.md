# Foxhound visual correctness versus our preserved Quality build

Compared exact sources and active presets:

- Our Quality: `c793e15fcac49e71cf6931051e470888f248642d`.
- Current Foxhound: `72949020a91cf3b940d874f2e1a623ad92364ea5`, based on upstream
  `7281175102a5c5347380e3fb550962dfe6b73986`, with our UI, foliage and section ports.
- Evidence, pinned source copies, hashes and diffs:
  `E:/GTA6-VIctory-Data/reviews/foxhound-visual-compare-20261130`.

**Our active Quality preset is more conservative about data correctness and
rendering completeness. Foxhound's active preset takes additional shortcuts,
while its source also contains useful newer graphics work.** This is a targeted
review of visual/coherence/pipeline paths across 14 source files, not proof that
every Foxhound renderer path is worse or an identification of the exact bad car.
No runtime code, active preset or executable changed during this review.
The key shadow, texture-refresh, draw, pipeline-selection, format-layout and
shader-emitter files checked also match current Main `c4620b48` byte for byte
between Main and this Quality revision. The Quality-specific output/upscaler
configuration is still distinguished below.

| Area | Our Quality | Current Foxhound | Assessment |
| --- | --- | --- | --- |
| GPU writes visible to the CPU and other copies | Ordinary mirrored writes queue writeback | `WC_NO_BACK=1` can bypass it for write-combined host copies at least 1 MiB | Highest-priority correctness risk |
| Rendering passes deliberately omitted | No equivalent hash blacklist in the pinned pipeline code/preset | Decal-heap relocation and heat haze/in-scattering hashes are omitted | Definite rendering-completeness difference; artifact causality unproved |
| Base texture upload budget | Default 250 ms ceiling, catch-up enabled | 16 ms ceiling, catch-up disabled; early pass 8 ms | More aggressive deferral; ceilings are not actual work spent each frame |
| Refresh during memory remapping | `TEXTURE_NO_WAIT=0` | `TEXTURE_NO_WAIT=1`, kernel-copy/partial-fill fallback | Availability/performance tradeoff; not proof of wrong data by itself |
| Submission copies/fills | `CARD_STEPS=0` | `CARD_STEPS=2`, ordered GPU-side operations | Potentially useful architecture, with extra visibility obligations |
| UI and foliage repair | Accepted and enabled | Our accepted fixes now ported and enabled | These particular repairs are present in both |
| Pixel output | FSR Quality 1706x960 to 2560x1440 | Native 2560x1440; FSR/FG off | Different workloads; the FPS reports are not a matched comparison |

## The strongest risk: writeback is deliberately skipped

Quality's `Shadow::gpu_writes` records a deferred GPU writeback for a normal
mirrored resource. Foxhound adds an early return when its write-combined
classification and size gate match. This is active: all 115 relevant reports
in the saved two-minute segment record declared WC writes left on the GPU.
Those counters contain overlapping declarations; they are **not actual changed
bytes, PCIe traffic, memory allocation or recoverable FPS**.

Foxhound's own source documents the consequences: the CPU can read older bytes,
a whole-page CPU upload can overwrite GPU changes elsewhere in that page, and
another host copy such as a texture can miss the GPU update. The 1 MiB condition
uses the **host copy's length**, not a demonstrated ownership contract for each
result inside it. It does not prove that every CPU-visible value in a large
copy is disposable. A write-combined memory property alone is not GPU-only
ownership, on either NVIDIA or this RX 7800 XT.

There is a relevant interaction with `CARD_STEPS=2`. That code performs buffer
copies on the GPU and calls `to.gpu_writes` for their destinations. Its intended
contract includes landing results into title memory and notifying watchers.
The WC skip can bypass that writeback path for qualifying destinations. This
is a plausible route to persistent stale textures/material data; the captured
green vehicle's resource has not been identified, so it remains a hypothesis.

## Other fidelity risks

`VICTORY_LEAVE_OUT` names `02384a60fda6f2d0` (decal-heap relocations) and
`731a39171b568298` (heat haze/in-scattering). Foxhound's pipeline readiness path
returns no pipeline for these, including after cache warm-up. Our pinned
Quality pipeline code has no equivalent deliberate hash exclusion. This does
not guarantee every Quality pipeline always compiles or runs successfully.
The cited upstream timing for the decal pass is not a measured RX 7800 XT cost.

The tighter texture budgets and disabled catch-up match a real observation:
refresh passes repeatedly reached their time limit and the two-minute queue
contained 73-10,190 due slots. All 23 periodic texture-admission checks said
room. Missing-update warnings and persistent visual failures are also recorded.
This supports examining freshness and scheduling, without proving that extra
budget alone fixes a wrong material. The queue includes non-visible slots.

Both builds use an ambient-light approximation with RT disabled. Foxhound also
enables its air clamp and a newer specular stand-in. These change appearance;
neither approximation is a reference Xbox image or proof of globally better
lighting. Soft roads in native Foxhound cannot simply be blamed on FSR.

## Useful newer code to retain or review for our base

- **Submission-prelude uploads:** Foxhound decides a texture upload after its
  submission-time refresh, reducing the risk of deciding from old data during
  command recording. The pinned Quality source lacks this implementation.
- **Early-depth handling:** it translates the console's eligible early
  depth/stencil behavior, including exclusions and cache-key handling. This
  targets depth/motion errors around glass, hair and related effects.
- **Narrow water-map addressing:** it adds a guarded 256x256 R32 render-XOR
  layout and calls it from the texture readback path. The pipe configuration
  follows the emulated Series X/S, not the host GPU. Source contains golden
  layout tests; this review did not rerun them or establish a visual/FPS gain.
- **First-scene producers:** named opening-scene/bake inputs get priority
  pipeline preparation. This addresses cold first-use misses rather than
  proving a steady gameplay improvement.

The ordinary section registry file is byte-identical in these two snapshots.
Our raw-twin construction repair and separate UI-plane design are also present
in the current Foxhound port. Reapplying those is not the next visual fix.

## Next controlled check

The new source evidence raises **`VICTORY_WC_NO_BACK=0` alone** to the first
correctness control: same executable, same scene, other settings unchanged,
fresh isolated saves and preserved caches. It restores the ordinary mirrored
writeback path without changing shader translation. It may increase copying,
GPU work or RAM use on this 7600/7800 XT/32 GiB PC; a correctness result must
precede any performance claim. No test was launched by this review.

If necessary, restore each omitted shader separately, with its pipeline ready
before judging a one-shot pass. Then examine non-waiting refreshes and texture
budgets individually. The earlier cap-off control remains useful for isolating
section splitting; neither that nor the new WC control has yet attributed the
artifacts. No unverified optimization is promoted to Main.
