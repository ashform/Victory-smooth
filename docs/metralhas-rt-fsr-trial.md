# Native RT and FSR Quality trial

The user reopened RT testing on 29 November and requested RT plus FSR. This
supersedes the earlier deferral for this isolated trial; Main is unchanged.
The successful no-RT candidate remains preserved at `e3b64a7a`, SHA-256
`E2601E1A481939E562E57D2DAF6C288AD833529965CAE601738AC18D50D91A2E`.

Branch: `codex/experiment-metralhas-rt-fsr-20261129`, reusing the clean E:
`worktrees/cool-fox` checkout. Source is the supplied `E:/metralhas-red/rt-dxr`
tree, pinned by its 254-file SHA-256 manifest
`86f6209a69cbf513058b1fae909c88c561ca461b893fd5d8ea28167ecb8e9427`.
The authentic upstream Git revision is unknown. Local import commit
`734d35f6` records that exact supplied source, not an upstream attribution.

This is a coupled graphics-feature trial, not an RT-only cost or FSR-only gain
comparison. The provided RT tree differs across 25 runtime/config files and
contains older allocator/watch behavior than its no-RT sibling. It adds native
DXR acceleration structures, builder interception, RayQuery lifting and the
associated binding/submission paths. The author's five-pass exclusion filter
keeps those passes on the original compute path. No frame generation or ray
regeneration is enabled.

Our validated 2 MiB physical-section policy, actual committed/reserved mode,
registry cleanup and DirectStorage boundary support are carried into this RT
tree. Normalized source comparison confirms those helpers and the complete
in-place/DirectStorage files match the tested no-RT port. Their earlier native
checks are reused, not claimed as newly rerun for RT. The full build/import and
actual RT/FSR activity results are recorded below.

The shader key includes native RT mode, filter and `NATIVE_RT_TWO_PASS` switches.
A separate RT-generated shader/pipeline cache prevents reuse of no-RT output;
only original image caches and the raw shader catalogue are copied. Initial
shader/driver compilation may make first-load FPS unrepresentative. Source
review is targeted, not a complete audit of this large runtime.

FSR Quality uses a 2560x1440 scene and 3840x2160 output. AMD's official SDK 2.4
tag resolves to `7539ae8b6568ad29ed78a753404351daf3b5cca7`. Only loader and
upscaler DLLs were downloaded to E:; SHA-256 matches the pinned installer values
and both Authenticode signatures validate as AMD. Upscaler file version is
4.1.2.4555. See `fidelityfx-verification.json` for immutable URLs and hashes.
[AMD's SDK release notes](https://gpuopen.com/learn/amd-fsr-sdk-2-4-rx-6000-ryzen-apus/)
and [RX 7000 upscaling support](https://gpuopen.com/learn/amd-fsr-sdk-2-3-blog/)
are references; actual provider selection is determined by this driver/runtime.
The HLE prefers offered FSR 4.1.2, otherwise selects available FSR 3.1 and logs
the fallback. Do not label the run FSR 4 until its log confirms that provider.

On the 7600 / 7800 XT 16 GiB / 32 GiB system, retain two build jobs and existing
E: tools/D: cache, 2 MiB sections, original worker count and required readbacks.
DXR allocates 64 MiB AS slabs, 16 MiB minimum scratch and bounded free pools;
those individual bounds do not prove a global VRAM cap. Monitor actual memory,
AS builds and missing-BLAS counters. An enabled flag alone does not prove RT.

Twenty-seven latest no-RT save files were copied and hash-verified after normal
close. Original saves, no-RT executable/profile/cache and Main/Confirmed remain
untouched. Evidence and build/launch helpers:
`E:/GTA6-VIctory-Data/experiments/metralhas-rt-fsr-20261129`.
The optimized diagnostic build passed the loader check with zero missing
imports in its three loaded modules. Runtime source is
`1382e9166dda13d8706ee14a69f0632f539e33c4`; the preserved executable is
`D:/GTA6-VIctory-Builds/metralhas-rt-fsr-1382e9166dda-20261129-144521/victory.exe`,
SHA-256 `00C0C174055CAA9597BF5B77D29BFBD0C67DC245618FCBB5816E5CB67E0ADD6C`.

The first launch confirms Tier 1.1 support, nonzero native BLAS/TLAS work,
FSR 4.1.2 context creation and temporal dispatch from 2560x1440 to 3840x2160.
That proves feature activity, not complete RT coverage or correct visuals.
The author filter retains five compute passes, and substantial cull masks remain.

The user reported still loading or stuck. A 30.044-second capture at
14:49:58-14:50:28 IST contains six process samples and five renderer intervals:
reported FPS averaged 3.2, frame time 318.4 ms, while an average 167.6 pipelines
were being made. CPU averaged 81.1% of the machine; private commitment averaged
29.52 GiB, GPU dedicated 11.60 GiB and shared 9.19 GiB. Available physical RAM
fell to 2256 MiB. These are loading/cache-warm-up observations, not a gameplay
benchmark or a measured RT cost. The sample logged no renderer/shader error
matches. System paging counters cannot identify game pagefile thrashing.

The first run closed through the normal window lifecycle. At the user's request,
the identical preset was relaunched at 14:52:28 IST with its generated cache
retained and another verified pre-launch save backup. At that point no
visual/gameplay pass, memory saving or FPS gain was established. Main and the
positive no-RT candidate remain untouched. `first-run-result.json` pins both
launches, proof lines and the first capture;
catalog sample `LOADING-METRALHAS-RT-FSR-20261129` retains this limitation.

The warmed restart subsequently loaded. The user reported correct-looking
graphics when asked about faces, lighting and water. A 30.04-second free-play
sample at 14:54:55-14:55:25 IST contains six renderer intervals: median reported
FPS 9.7, range 4.0-10.3, median frame time 103.15 ms. The 4 FPS interval is
retained; this is not a stable minimum-FPS claim. No renderer/shader error
matches were logged in the sample. Native AS activity continued, with zero
missing/null BLAS in the inspected counter lines. Exact location/camera and
stationarity were not confirmed, so this is a short visual trial rather than
a paired performance comparison. Main's normal scene baselines are unchanged.

Keep this preset experimental. It establishes that this PC can run the native
RT/FSR path with a brief positive visual report; it does not establish a gain,
isolated RT cost, complete RT coverage, lower memory use or long-term stability.
The no-RT `e3b64a7a` build remains the promising performance candidate.
`result.json` and sample `GAMEPLAY-METRALHAS-RT-FSR-20261129` retain the evidence.

To repeat this RT preset after closing any running game normally:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "E:/GTA6-VIctory-Data/launchers/Play-Metralhas-RT-FSR.ps1"
```

The preserved no-RT desktop launcher still selects the no-RT candidate. This
RT helper uses isolated saves/cache and makes a verified save backup at launch.

Later memory review, 29 November: the user noticed growth during longer play.
The same run's saved counters confirm AS backing capacity increased from
640 MiB at 14:54:55 to 2624 MiB at 15:05:33 IST, a 1984 MiB increase over
637.4 seconds. Across 605 counter rows, backing capacity never decreased.
The AS map grew from 3474 to 9018 entries; available slab space ended at
115.7 MiB. Thus this is not merely a large empty pool. Unavailable capacity
includes both live and not-yet-reclaimed slices, not solely live geometry.

Source review at runtime revision `1382e9166dda` found two retention mechanisms
in `crates/victory-gpu/src/dxr.rs`. The private global `AS_MAP` inserts/replaces
entries, with no age/lifetime eviction path. `SlabAllocator` recycles retired
ranges after completion, but retains backing slabs for the process lifetime.
Its 1536 MiB `dxr_room_kept` setting is texture headroom accounting; it saturates
at zero as AS memory grows and does not cap AS allocations. Individual free-pool
bounds therefore do not make the whole RT memory stack bounded.

The final three reported frame intervals were 5.0, 4.7 and 5.8 FPS at
7251-8170 draws, with zero pipelines being made. Shader warm-up alone does not
explain these later intervals. The route and camera were unconfirmed, however,
so memory retention is not proved to cause the slowdown or to be its only cause.
No new visual pass, final private-RAM measurement or actual VRAM residency trend
is established by these AS counters. Cumulative upload MB measures traffic.

The game had closed normally before the attempted extra live capture; no game
was relaunched and no runtime change was applied. This qualifies the earlier
short positive report: keep RT experimental. The next useful RT change would
track guest-allocation lifetime and live TLAS references, retire obsolete
structures after safe GPU completion, then release wholly unused backing slabs
without breaking stable slice indices. A blind hard cap or empty-pool trim alone
would not address all observed retained capacity safely.

Evidence: `memory-growth-review.json`, `memory-growth-timeline.json` and catalog
sample `PLAY-METRALHAS-RT-MEMORY-GROWTH-20261129`. Main/no-RT do not use this native
RT allocator, so this finding does not establish the same problem in those builds.
