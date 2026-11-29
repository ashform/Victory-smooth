# Ray-tracing research, 29 November 2026

Later that day the user requested an isolated native RT plus FSR Quality trial
on the supplied metralhas RT tree. See [the trial record](metralhas-rt-fsr-trial.md).
That reopens this feature experiment; the working no-RT candidate and Main are
preserved. The deferral and research below remain historical evidence.

Later decision, 29 November: **RT work is deferred by the user because it is not
mature enough.** The source pins below remain reference material. The active
direction is the [architecture roadmap for our own base](base-architecture-roadmap.md);
the morning RT recommendation below is superseded, with no RT code imported.

Research only, requested for the next morning's work. No renderer code,
launch settings, executable, saves or running game were changed. Review base:
`main` at `d1e80b88bc2de6cc5022f70db3127798437301c4`; normal executable remains
the preserved descriptor-batch build. This is a graphics-feature investigation,
not a demonstrated FPS improvement.

## What our base can already do

`crates/victory-gpu/src/pipeline.rs::builder_runs` permits the translated console
structure-builder shaders only when `VICTORY_BVH_BUILDER=1` and their pipelines
are available. Our normal preset leaves that switch unset. The preserved
`BALCONY-GPU-DIAG` sample counted about 319 disabled builder stages per frame,
with no compilation wait. No particular old visual artifact was traced to those
skips. That intrusive capture is not a normal-play FPS baseline.

Our inherited [RT implementation notes](fork-ray-tracing.md) describe compute
builder/traversal and an emulated per-node ray test. Their dated +40 ms card-time
observation and dynamic-structure overlap/copy-size bugs are upstream history,
not a measurement of today's Main on our PC. Simply enabling that path might
improve missing lighting while adding work or exposing correctness problems.
Main has no equivalent native `dxr.rs` manager or `rayquery_lift.rs` implementation.

## First candidate: native hardware DXR

**maren-halv/VIctory-DXR now redirects to
[maren-halv/VIctory-Fast](https://github.com/maren-halv/VIctory-Fast).** Pinned
default head: `2472db10a6e18c736b69ece5e2135f210aaf6abc` (28 November UTC).
Relevant earlier feature integration:
[`2733eae7877f72e4a30c8dec6313f37dc8c233af`](https://github.com/maren-halv/VIctory-Fast/commit/2733eae7877f72e4a30c8dec6313f37dc8c233af).

Targeted source inspection found actual integration across these components:

- `victory-hle/src/modules/bvh_builder.rs`: intercepts console builder entry
  points, with forwarding paths into the title's own DLL.
- `victory-gpu/src/dxr.rs`: creates host geometry/instance acceleration
  structures, extracts static geometry from console BVHs, records work on
  submission, manages compaction, pooled buffers and deferred retirement.
  `enabled()` checks DXR Tier 1.1 and `ID3D12Device5` support. The source has
  VRAM-headroom reserves and liveness-based collection; these are not measurements
  of savings on our PC.
- `victory-shader/src/emit/rayquery_lift.rs` and lowering: recognizes console
  traversal loops and emits DXIL inline `RayQuery` operations. Host submission,
  descriptors, shader bindings and memory code participate in the feature.

This is a substantial, coupled renderer/shader/HLE change, not a file to copy
or an environment variable that can activate native DXR in our current build.
The two central source files alone are about 10,085 and 12,546 lines at this pin.

The [pinned README](https://github.com/maren-halv/VIctory-Fast/blob/2472db10a6e18c736b69ece5e2135f210aaf6abc/README.md)
reports 39.0-39.6 FPS settled, with 26.6-29.3 in heavier scenes, using a Ryzen
7 7800X3D / RX 9070 XT / 32 GB PC and 1080p-to-1440p FSR. These are author
reports with a different CPU, GPU, settings and much broader optimization stack.
They do not establish this RT port's benefit, visual correctness or expected
FPS on our Ryzen 7600 / RX 7800 XT / 32 GB machine at native 1440p.

### Cache correctness item before any experiment

Open [PR #2](https://github.com/maren-halv/VIctory-Fast/pull/2), head
`3e4f59bd4903fce610097f46296c1bd7b8429060`, against the pinned main, adds the
effective `VICTORY_NATIVE_RT_TWO_PASS` bit to the translation cache key. Inspection
of main's `shader_cache.rs` confirms that this option is absent from its listed
native-RT key switches; the PR changes that file and adds a disk-cache regression.
The author reports six passing cache tests, not a gameplay or FPS test. Review
and port the correct key if adopting the lowering; use an isolated cache anyway.
No PR code has been applied here.

## Other references

**[DexNom/VIctory (RayTime)](https://github.com/DexNom/VIctory)** at
`4ad869278a348826516e9c3255ff3fd5a947c7c7` remains a compute-translated builder
and traversal reference. Its [benchmark](https://github.com/DexNom/VIctory/blob/4ad869278a348826516e9c3255ff3fd5a947c7c7/BENCHMARK.md)
reports a City RT write-tracking repair from 3,469 to 969 ms/frame (0.29 to
1.03 FPS) on a 7900 XTX. The README reports warm waterfront samples around
1.1-1.3 FPS on that test system (64 GB RAM). It also describes static-only BVH
mode, which can omit moving-object shadows/reflections. Useful correctness and
write-tracking references; not a sensible whole-base replacement for our tested
10-12 FPS setup merely to obtain RT. No runtime source from it was imported.

**KLBF Lab** current main `34a6704059e41b25fe47fd494d10126d34b6de96` was
checked at README level only. Its current stable description still lists black
mirrors needing RT, foliage issues and other omissions. That page does not
justify treating its current preset as complete RT. An older third-party 6.7-FPS
RT figure was not adopted as current evidence. Mandy's current head metadata
was saved, but its full code/PR queue was not re-audited for this narrow request.

## Morning recommendation for this PC

Keep Main and the broader-tested fallback. Prefer investigating the native-DXR
candidate on an isolated `codex/` experimental branch over switching bases.
First establish the dependency boundary and review exact source/build/dependency
changes; the inspection tonight is not a full security or correctness audit.
No foreign helper or downloaded binary was executed.

Probe actual DXR Tier 1.1 / SM 6.6 support on the selected adapter and driver.
Retain our confirmed HUD/tree fixes, save isolation, fence-completion retirement
and launch settings. Do not blindly inherit RDNA4 wave settings, FSR/frame
generation, 8-way recording or unrelated memory rewrites. Bound new structures,
scratch and queues for 16 GB VRAM / 32 GB RAM, with valid fallback behavior.
Our existing local-VRAM pressure makes this a material integration concern.

After the source review and necessary checks, use one repeatable interior plus
a nearby street for lighting, shadows/reflections, error counters, frame time,
local/shared VRAM and committed RAM. Warm the distinct shader cache first.
Only investigate longer routes if structure lifetimes or streaming need it.
Compare the same render resolution and real frames; report visuals separately
from speed. No FPS prediction or automatic merge is warranted yet.

Raw pinned source, API metadata, selected diffs and benchmark text are preserved
under `E:/GTA6-VIctory-Data/reviews/ray-tracing-20261129/`; `review.json` is the
compact index. No new gameplay sample was fabricated for this research.
