# GPU timing and readback investigation

The user authorized the next investigation after descriptor batching reduced
CPU work without an established FPS gain. First collect the existing GPU
timing diagnostic before deciding whether to port demand-driven readback from
the reviewed Flamingo implementation (`1a7aa791600143da61af6bd7f5be8219982f9d31`).
No new readback implementation has been imported or enabled yet.

The executable is the existing merged main binary, SHA-256
`9CCEED71D11C89064069658E3916B6DEEBCE40C94840D0B6B3EE70F40CCA8029`, from runtime
revision `9ff015f77dbe2be07443794e23a4cf6fbd9c3330`. Console/settings remain
Series X / native 1440p with the accepted tree/HUD, section and descriptor-copy
changes. There is no source rebuild for this diagnostic.

## Diagnostic behavior and interpretation

- `VICTORY_GPU_TIMING=1` times each list separately, using fences plus GPU
  timestamps around noted commands. The existing implementation disables normal
  late/relay scheduling and splits submissions into list groups.
- `VICTORY_D3D12_DRED=1` enables the command notes needed by the timestamp path;
  the normal preset uses light DRED. Full markers and serialization add overhead.
- The resulting FPS is **not** a normal-play comparison or a regression result.
  Prefer broad list categories and measured command intervals as leads, then
  verify a proposed improvement under normal scheduling.
- The command query heap has 4,096 timestamps. On lists exceeding 4,095 noted
  commands, the terminal measured segment can contain an unlabelled tail. Do
  not attribute that segment entirely to its last label. Check slow-list command
  counts and prioritize category totals if coverage is uncertain.
- List send-to-signal wall time includes queue/driver/fence effects; command
  timestamps describe GPU intervals. Neither is automatically an exclusive
  critical-path cost in the normal overlapping renderer.

The last normal capture reported about 16 ms landing/copy-back and 9 ms snapshot
work per frame. They overlap other activity and must not be added as a promised
25 ms saving. Demand-driven readback is a candidate only if unnecessary CPU
materialization/copy work is material; it needs complete fault, alias, remap,
internal-reader and queue/fence review against this older base.

## Run and evidence

Evidence/tools/profile: `E:/GTA6-VIctory-Data/experiments/gpu-timing-20261128`.
Large logs, capture and isolated saves:
`D:/GTA6-VIctory-Data/experiments/gpu-timing-20261128`.
Original canonical saves and normal profiles are preserved; initial copies of
27 save files were verified. Tools remain on E:, with cache/TEMP on D: because
E: is nearly full. The import-only check passed; the diagnostic launched at
23:18 IST on 28 November, PID 18420.

## First attempt and normal-play restoration

The user reported about **4 FPS** before confirming the requested stationary
street sample. The game had already closed normally when checked: its log ends
with window-close, suspend and title-end messages, without a detected ERROR,
panic, device-removed/hung/reset, GPU-fault or out-of-memory pattern. No forced
termination was used. This is a diagnostic usability failure, not an established
regression of the unchanged main executable or a new readback patch.

Seven activity intervals reporting at least 100 lists/frame remain in the log,
from 17:49:46 to 17:50:20 UTC. No fixed camera/location was confirmed and no
stationary process/GPU-counter capture was started. Their arithmetic means of
reported per-frame values are about 261 lists, 81.8 ms list send-to-signal wall
time (69.6 title, 10.2 preludes, 2.0 compares), with 50.1 ms of noted title
commands. The final interval's top labels include compute `8bbcbda6008eaa37`
(3.15 ms), compute `39f0e9aeb156a61c` (2.95 ms) and alias copies (2.26 ms).
These are disturbed, uncontrolled diagnostic leads. Timestamp coverage and
overlap limits above apply; they do not establish normal critical-path costs,
shader bugs, an avoidable readback cost, or an FPS gain from removing any label.

Normal **Main / Series X / 2560x1440** relaunched at 23:24 IST, PID 23016, with
GPU_TIMING absent, DRED light, descriptor batching enabled and the same executable.
The source and normal preset were not changed by the diagnostic. Canonical saves
were not replaced by the isolated diagnostic copies; those copies remain on D:.
A verified normal-launch save backup is retained at:

`D:/GTA6-VIctory-Backups/saves/20261128-232444-527-Main/data`.

The launch manifest is `D:/GTA6-VIctory-Local/logs/latest-launch.json`.
`result.json`, `restoration.json` and the reproducible `tools/analyze-timing.py`
are under the E: evidence directory; the result records the raw log SHA-256,
selected intervals, fatal-pattern search and interpretation limits. No matched
normal-setting FPS recovery sample has been taken.

## Completed balcony capture after the user accepted the slowdown

The user explicitly accepted low FPS for diagnostics. The preset was relaunched
at 23:28 IST, PID 10648. After the user reported being at the balcony, a bounded
60.047-second capture collected 12 process/counter samples and 10 renderer/timing
intervals. Visibility and a fixed view were requested; the exact response was
"at balcony", without independent video verification. The user later reported
no new graphical problems and closed the diagnostic normally.

Capture: `D:/GTA6-VIctory-Data/experiments/gpu-timing-20261128/diagnostics/20261128-233103`.
The first attempt's result/restoration/manifest are retained with `-attempt1`
suffixes under the E: evidence directory. The final result uses this bounded
capture instead of the first attempt's unconfirmed activity selection.

| Measured diagnostic value | Reported per-frame interval mean |
| --- | ---: |
| Frame time | 242.9 ms (4.12 FPS in renderer statistics) |
| Recording on all threads | 717.9 ms |
| Command notes within that recording | 485.0 ms |
| List send-to-signal wall time | 101.3 ms across 305.5 lists |
| Title list wall time / noted title GPU intervals | 86.7 / 63.9 ms |
| Prelude list wall time / compare list wall time | 12.0 / 2.5 ms |
| Submitting-thread preparation / copy preparation | 63.2 / 31.0 ms |
| Relay/copy-back diagnostic | 44.3 ms, 47.7 MB |

`HostList::note` accounts for the expensive command-note path: timestamp query,
label formatting, capture callback, UTF-16 marker, and notes locking/storage.
`C::NoteNs` measures it. All-thread note/recording totals overlap worker threads;
485 ms is **not** 485 ms added to frame time. The very large notes cost and
serial waits explain why this diagnostic is unsuitable for regular play. It
does not show a normal-play performance regression. The normal preset already
disables these full markers.

No fatal, shader-error or failed-counter pattern was found in the bounded log;
the user reported no new graphics problems. About 319 draws/dispatches per frame
were dropped because a ray-tracing structure-builder stage is off. No pipelines
were being compiled and pipeline wait was zero: these drops are a known missing
path, rather than proof of cache warm-up or a new shader compilation failure.
This does not establish the cause of any earlier visual artifact.

The final interval's largest individual labels were compute `39f0e9aeb156a61c`
(3.73 ms), compute `915ed81ea580a276` (2.95 ms), alias copies (2.11 ms), and
compute `f22a76fcb967ee59` (1.46 ms). These are labels for investigation, not a
single proven broken shader. Query coverage is bounded as described above.

Process samples averaged 27.17 GiB private memory, 21.71 GiB working set,
11.31 GiB dedicated GPU usage and 7.59 GiB shared GPU usage. System commitment
was 50.28/78.52 GiB with about 3.57 GiB RAM available. Shared GPU allocations do
not by themselves prove VRAM eviction; system paging counters include mapped
files and do not establish game pagefile thrashing. GPU 3D-engine utilization
was about 33.5%, while the renderer's queued/idle estimate was 41.2% busy. These
different measurements must not be added or treated as normal-play utilization.

Normal Main was relaunched again at 23:32 IST, PID 10296, verified as Series X,
2560x1440, light DRED, descriptor batching on, with GPU_TIMING absent. Its
verified save backup is
`D:/GTA6-VIctory-Backups/saves/20261128-233237-695-Main/data`.
Canonical saves were not overwritten by diagnostic data; isolated copies are
retained. Launch/import/startup and a responding process were verified, without
claiming a matched normal-gameplay FPS recovery sample.

## Readback port scope and decision

The normal renderer's earlier approximately 16 ms landing/copy-back remains a
lead. This diagnostic changes landing/scheduling behavior, so its 44 ms cannot
replace that normal measurement or be promised as recoverable frame time. GPU
game commands, CPU preparation and memory synchronization all have meaningful
cost; this test does not establish a single normal critical-path bottleneck.

Flamingo's pinned reference defers GPU-written 64 KiB blocks across all mapped
aliases and fetches on the first CPU fault or internal read. It uses a dedicated
copy queue and also hooks internal reads, kernel writes, remaps and unregister.
Its relay code is split into `host_relay.rs`; our base retains those paths in
`host.rs`, so it is not a drop-in module. A bounded adaptation must preserve:

1. Protection of every alias and the arming/remapping generation handshake.
2. Materialization before internal reads, kernel writes, remaps and release;
   write-watch handling alone cannot detect every CPU read.
3. Queue/fence ordering for the last GPU write and following GPU overwrites;
   the fault path must not wait for a lock held by the submitting/landing path.
4. Source/resource lifetime, racing faults and error handling without exposing
   stale bytes, plus eager fallback for unsupported ranges.
5. Bounded scratch/cache retention for the 32 GiB RAM / 16 GiB VRAM machine,
   with the current eager path available when the feature is disabled.

No lazy-readback code was imported or enabled. Continue that dependency review
before an isolated implementation; avoid a full memory-stack import. If more
GPU profiling is needed, asynchronous aggregate queries that preserve normal
submission scheduling would be more representative. No further intrusive
capture is required to establish that full diagnostic markers are expensive.
