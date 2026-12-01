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
