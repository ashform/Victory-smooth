# Bounded ReBAR scratch upload experiment

Branch: `codex/perf-rebar-scratch-20261129`, from main
`98d63d085c03f78af772899365d72d15c4e91046`. Main/Confirmed executables, presets
and saves remain preserved. Reference:
[KLBF cbce8b4099d4f284c387c26e16d4a88109bf1da6](https://github.com/PastiiJay/klbf-lab/commit/cbce8b4099d4f284c387c26e16d4a88109bf1da6).

A local standalone D3D12 probe selected AMD vendor `0x1002`, device `0x747e`
(RX 7800 XT). OPTIONS16 returned success and GPUUploadHeapSupported=true.
One-MiB GPU_UPLOAD buffers created and mapped successfully in COMMON and
GENERIC_READ states. This proves availability, not game FPS improvement.
Probe source/build/result: `E:/GTA6-VIctory-Data/experiments/rebar-upload-20261129`.
Existing E: MSVC and installed Windows SDK headers were used; no tool installation
or Windows/BIOS change was needed.

## Adaptation for this PC

The upstream patch redirects generic upload buffers. Our base's bulk sender
already has an optional `VICTORY_SEND_BAR` path whose source records slower CPU
filling despite faster GPU copies; those historical numbers are not a new local
measurement. Avoid silently enabling that path through a generic fallback.

This experiment instead enables **command-list scratch only** with
`VICTORY_REBAR_SCRATCH=1` (unset/off preserves ordinary uploads). Texture staging,
bulk sends, panels and other generic upload callers stay unchanged. Scratch is
CPU-written and GPU-read; GPU_UPLOAD mappings must not become CPU comparison or
snapshot buffers. Normal scratch pooling and completed-list lifetime remain.

The borrowed per-buffer 32 MiB ceiling and 80% reported local-VRAM-budget check
are retained. Allocation charges round up to 64 KiB, with an additional **256 MiB
cumulative per-process quota** for optional allocations on the 16 GiB card. It
is not a live-usage counter: successful charges are not returned on release,
so a long run can conservatively revert to ordinary uploads. Failed creation
returns its reservation. Concurrent quota claims are atomic. Budget queries
are admission snapshots; other game/system allocations can change independently.

GPU scratch uses GENERIC_READ to preserve the original upload resource-state
contract, and keeps the existing residency/mapping synchronization. Failure,
unsupported capability, unknown/short budget, oversize and quota exhaustion all
fall back to ordinary upload memory. No dependency waits are removed.

Counters distinguish creation/fallbacks from bytes handed out through pooled
CPU/GPU scratch, so reuse remains observable after startup. Bytes handed out are
not measured GPU traffic or FPS savings. A restart is required to change the
feature; an in-process A/B toggle would mix previously created pool resources.

Initial checks: boundary/overflow and concurrent-quota tests, then an explicit
native GPU readback test for CPU-filled GPU scratch, clone/pool lifetime and
oversize fallback. A short same-build control/enabled comparison is warranted
only after those pass and the path is active. Graphics remain Series X native
1440p, light DRED, accepted raw views/HUD and descriptor batching, 2 MiB physical
sections and original 4 MiB mirror windows. No lazy readback, guard-lock patch,
shader rewrite, frame generation or timing serialization is included.

## Focused validation and control launch

Implementation/build revision:
`68fb48e5fca45fb6ceece68b2d617e3d60744043`.
Two boundary/overflow/concurrent-quota tests passed. The explicit RX 7800 XT
test passed real GPU readback of CPU-filled scratch, pooled memory-kind retention,
resource clone lifetime and ordinary-heap fallback above 32 MiB. Diagnostics
Clippy passed with warnings denied. The standalone probe additionally confirmed
process-memory copying into both GPU mappings, matching the API used for fills.

The optimized build and import check passed. Executable SHA-256:
`54F52C9EBEE3AA7B242DD8D009ECEA6F9543570A6542A4BF4FF6567053A5905D`.
Both variants start from separately verified copies of the same 27 save files.
The Off control launched at 00:57 IST, PID 20448, with the same Series X / 1440p
graphics and normal scheduling. A user-confirmed street sample is being taken;
the enabled run and paired result remain pending. No FPS gain is established.

Compiler output, build snapshot, captures and test data stay on D: with tools
and small metadata on E:. A formatter proxy briefly auto-installed a duplicate
Rust 1.98.1 toolchain in the default C: root; that newly created duplicate was
removed with rustup and its absence verified. Validation/build use the existing
E: toolchain with auto-install disabled. No BIOS or Windows settings changed.

## Paired street result

The user confirmed the same street/camera and correct graphics in both runs,
and reported no new graphical problems during the enabled test. Each capture
lasted about 60 seconds; the first ten seconds were excluded from the frame
comparison, leaving ten renderer intervals per variant. Same executable and
settings, differing only in `VICTORY_REBAR_SCRATCH`:

| Metric | Off | On |
| --- | ---: | ---: |
| Mean interval frame time | 90.63 ms | 88.54 ms |
| FPS from that mean | 11.034 | 11.294 |
| Draws/frame | 9,847 | 9,788 |
| Ordinary scratch handed out/frame | 14.074 MiB | 13.916 MiB |
| GPU scratch handed out/frame | 0 MiB | **0 MiB** |
| Budget fallbacks/frame | 0 | 3.073 |

**No ReBAR FPS gain is established.** The enabled renderer really used GPU
scratch earlier (roughly 13-15 MiB/frame, about 142 MiB cumulative charges at
one startup/early-world point), but none was handed out during the matched
street capture. All its new allocation requests there fell back on the budget
check; unsupported, failed, oversize and quota fallback counts were zero.
The cumulative charge was 182.25 MiB, below its 256 MiB limit. That is not live
VRAM usage and is not evidence that the quota caused this fallback.

The captured host memory log reported approximately **14,505 MB local budget
and 12,106 MB in use**. Its 80% threshold is about 11,604 MB, so admission was
closed despite the card having physical memory/headroom left. This is the
chosen conservative policy, not a claim that all 16 GiB VRAM was exhausted.
The small +0.260 FPS (+2.36%) reading occurred with 0.60% fewer draws and no
GPU scratch use in either capture. It cannot be attributed to the feature.
No reverse-order repeat was performed; population, lighting, time of day,
run age and streaming remain uncontrolled. CPU/GPU timings overlap.

Both bounded captures had zero detected errors, shader errors and counter
errors. Off/On private-memory means were 28.388/27.933 GiB; working-set means
23.622/23.035 GiB. Different runs/residency do not establish allocation savings,
especially when the intended GPU path was inactive in the compared window.

Decision: keep the bounded adaptation **off/unmerged** and preserve its source,
binary and evidence. The next useful review concerns VRAM retention/pool
lifetime and admission headroom, rather than repeating this FPS test unchanged.
A future policy adaptation needs an explicit memory margin and actual path-use
evidence; do not simply remove the guard to make a comparison look positive.
Resource-type-aware scratch reuse is a possible follow-up, not a diagnosed
pool bug from these samples.

Evidence:
`E:/GTA6-VIctory-Data/experiments/rebar-upload-20261129/comparison.json` and
`D:/GTA6-VIctory-Data/experiments/rebar-upload-20261129/{Off,On}/diagnostics`.
The phase JSON retains exact source/hash/settings and raw-log paths. No asset
or new external binary was imported; the local probe was built from its saved
source with existing tools.

## Restoration

After user shutdown, all 27 latest On save files were verified and carried over.
Original canonical data remains at
`E:/GTA6-VIctory-Data/experiments/resolution-1440p/data-before-rebar-scratch-20261129-010916-482`;
seed and both working copies remain on D:. Main relaunched at 01:09 IST,
PID 21292, with `9CCEED71...`, Series X/1440p, light DRED, descriptor batching
and no ReBAR/guard experiment or timing mode. Additional latest-save backup:
`D:/GTA6-VIctory-Backups/saves/20261129-010917-152-Main/data`.
Full inventories are in the experiment's `restoration.json`.
