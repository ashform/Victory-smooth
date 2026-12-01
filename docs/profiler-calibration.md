# Profiler calibration, 1 December 2026

The controlled test validates three useful measurements: actual CPU running
intervals from ETW, frame intervals on a shared QPC clock, and live PresentMon
GPU-busy time. It does **not** validate the saved GPU packet/queue reconstruction.
No game optimization or FPS improvement is claimed.

The independent D3D12 program runs sleeping, CPU-work and GPU-work phases on
the RX 7800 XT. It records its own CPU times, presentation markers, GPU query
timestamps and clock calibration. Original Main/Confirmed/Menu executables
were hash-verified; synthetic captures do not access game assets or saves.

| Trace-run phase | Actual scheduled CPU, ms/frame | PresentMon CPU span, ms/frame | Bracketed GPU work, ms/frame | Live GPU busy, ms/frame |
| --- | ---: | ---: | ---: | ---: |
| Sleep | 0.588 | 31.085 | 0.003 | 0.550 |
| CPU work | 25.354 | 25.373 | 0.003 | 0.471 |
| GPU work | 0.443 | 8.570 | 8.274 | 8.590 |

The CPU span includes deliberate sleep or fence waits. `GPUTime` includes
`GPUWait`. Neither is actual CPU execution or useful shader time. GPU-busy
also includes present/driver work outside the probe's narrow timestamp
bracket. CPU `GetThreadTimes` values are quantized and omit some CSV/message
work outside that bracket; scheduler measurements cover the whole phase.

PresentMon's frame-start QPC matches the previous native present-stop marker,
not our loop-start marker. The median frame-interval discrepancy was
0.0001 ms, with a 0.0256 ms maximum in the traced test. These are comparison
errors, not a claim about physical timer accuracy. CPU scheduling covers the
complete workload, avoiding the old short retained suffix.

The saved-trace GPU decoder returns zero packets attributed to the test app.
That is **unavailable data**. A separate native ETL reader found 1,500 target
DXGI events, including 727 present starts/stops, plus 33,198 target DxgKrnl
events in the WPR-only control; it reported no lost events or buffers.
Full-keyword, single-collector and record-before-process retries did not
restore GPU reconstruction. CPU-only offline present decoding works when
GPU/display tracking are disabled. The cause remains unresolved.

For gameplay, pair the calibrated **live** frame/GPU-busy CSV with actual CPU
scheduling on the same QPC clock. Keep packet/queue fields unavailable and
check complex-game coverage before attribution. Bracket short CPU traces with
light-only windows; sequential synthetic throughput differences contain
clock/cache/background variation and do not establish observer overhead.

`Record-Gameplay.ps1` now supports opt-in GPU metrics, file-mode WPR, bounded
short routes and light process-only sampling. Legacy defaults are preserved.
The baseline uses the unchanged Main Quality executable and explicit existing
default eight recording workers. Six workers remains an untested candidate,
gated on evidence of contention/preparation delay.

Evidence, rejected hypotheses and calibration scripts are preserved under
`E:/GTA6-VIctory-Data/experiments/profiler-calibration-20261201`. Tools remain
under `E:/GTA6-VIctory-Tools/diagnostics/profiler-fix-20261130`. The PresentMon
reference is version 2.6.0 at
`e13fce6acdb55a808fd8318175a56863e532d95f`; no rendering code was imported.
The calibration branch starts from the preserved menu checkpoint
`881cd309a705c0886cacb93063bcc251ead9805b`. Main remains at
`36d592350703d36897e27a863bcb2142470607a6`.

## Main gameplay capture, 1 December 2026

The user approved the recorder retry. Its named sessions completed and cleaned
up; the user later closed the game normally. Main's executable and Quality
settings remained unchanged, including eight recording workers. Latest trial
progress and the previous Main data were backed up and hash-verified before
progress was copied back to Main. The game is left closed.

Evidence: `E:/GTA6-VIctory-Data/experiments/worker-budget-20261201/result.json`.
The `capture-8` folder retains raw data, the pinned recorder, analysis script,
QPC markers, decoded CPU intervals and the user's visual reports.

* The bounded route lasted 90.45 seconds. The requested CPU trace lasted 12
  seconds; saving/merging took additional time and is excluded from the light
  comparison windows. The 1,027,604,480-byte ETL contains 6,681,110 events;
  the raw reader reported zero lost events/buffers.
* A fully covered ten-second CPU window contained 138 complete presents,
  averaging 72.01 ms / 13.89 FPS. The game averaged 8.94 logical CPUs running.
  Its eight recording workers collectively ran for 23.82 CPU-seconds and
  waited runnable for 20.26 thread-seconds. Those parallel totals are **not
  frame time or recoverable savings**. Per-worker positive ready-wait p95
  ranged from 1.03 to 1.79 ms; individual maxima reached 33.91 ms.
* The submission thread ran for 6.62 seconds and waited runnable for 0.76
  seconds in the same ten-second window. Scheduling pressure is observed;
  an exclusive frame bottleneck and the benefit of reducing workers are not
  established. Tracing can affect scheduling.
* The light pre-trace interval averaged 72.01 ms / 13.89 FPS over 229 frames.
  The short post-merge interval averaged 82.56 ms / 12.11 FPS over 87 frames.
  The scene and stationary hold were not confirmed, so these are **not a
  matched fixed-view baseline, an observer-overhead estimate, or a gain**.

Main enables `VICTORY_CARD_AWAKE=1`. In the exact Main source revision
`568865f485c690c1c1cfe0f27b8c6ef748907e71`,
`crates/victory-gpu/src/host/awake.rs` continuously dispatches a small compute
task on its own queue while submissions continue. That keeps clocks up and
also counts as GPU activity. PresentMon's aggregate GPU-busy values in this
run therefore include the clock keeper; near-100% busy **does not establish
scene-rendering saturation**. This is a workload-attribution limitation, not
proof of a PresentMon bug or proof that the helper reduces FPS. Isolate game
queues or explicitly control the helper before using aggregate busy to decide
CPU versus GPU limitation. Saved packet reconstruction remains unsupported.

The user initially reported flashing broken shaders, then reported not seeing
them on the second play. Record this as intermittent and unresolved; no visual
fix or clean timed visual pass was established in this capture.

The offline decoder now supports `--cpu-only`, avoiding unsupported GPU packet
materialization for large traces. Its CPU CSV is byte-for-byte identical to
the previously calibrated decoder on the retained synthetic trace, SHA256
`2CBFFCD002ACF1095B1A793F468DDB7D55AD7029B19389AEF012EF40FF15963E`.
The recorder's future light-mode counter count also reports zero when no PDH
counters were requested; the original raw capture's spurious count is retained.
Neither tooling change modifies the game renderer.

The six-worker preset is prepared, with a separate verified save copy and the
same Main executable, cache, Quality mode and texture policy. Only
`VICTORY_THIN_THREADS` changes from eight to six. It has **not been launched
or measured**, and Main still uses eight workers. Next: one labelled, repeatable
view with short light-only control/enabled captures; no repeat of the heavy
CPU trace is needed for that comparison. A scheduling benefit must translate
to whole-frame improvement before adoption.

The preserved helper is
`E:/GTA6-VIctory-Data/launchers/Play-Worker-Budget.ps1`, with `-Workers 8` or
`-Workers 6`. It reuses Main's existing executable, requires normal closure
before another launch, and performs the usual verified save backup. A rebuild
is unnecessary for this preset test. The desktop Main shortcut retains the
normal eight-worker profile.
