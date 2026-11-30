# Profiler repair checkpoint, 30 November 2026

User requires proof before further performance patches. Current runtime is
unchanged. A user-requested Foxhound trial arrived during this setup; keep its
results separate from profiler validation and resume the outstanding gates.

Tools are under
`E:/GTA6-VIctory-Tools/diagnostics/profiler-fix-20261130`.
Microsoft.Windows.EventTracing.Processing.All is pinned to 1.12.10. NuGet CLI
6.14.0 was Microsoft-signature verified, SHA256
`92DBED160DDEE0F64B901E907439E021211B428E57C089ECC12FC38DCC4BD9A5`.
Packages and caches were installed on E:; no .NET SDK installation was needed.
The decoder uses the installed Windows framework and E: Roslyn compiler.

PresentMon event setup reference: official v2.6.0 commit
`e13fce6acdb55a808fd8318175a56863e532d95f`,
`PresentData/PresentMonTraceSession.cpp`. Metadata/source copies are preserved.
The old GPU.Light profile omitted DXGI presentation-provider events used by
PresentMon. Its successful stop and zero lost-event counter did not validate
required event/provider coverage.

`scripts/profiling/Decode-Trace.cs` is an offline decoder, not a game patch. Its
executable/dependencies live in the tool folder's `decoder` directory. It exports
CPU running/ready/waiting intervals and GPU DMA packets with raw timestamps.

The saved street ETL now decodes 156,792 context switches, 83,501 ready events
and 68,162 target-process thread activities, including named layer workers.
The exported CPU timeline spans only **2.784 seconds of the approximately
11-second trace**. Memory-mode buffers retained a suffix; zero reported lost
events did not mean the whole interval was preserved. GPU DMA packets attributed
to the target remain zero. These findings expose capture/decoder gaps, not a
game FPS cause. Keep raw outputs at
`E:/GTA6-VIctory-Data/experiments/profiler-proof-20261130/old-street`.

Outstanding gates:

1. Correct required presentation/GPU providers and preserve beginning/end/state
   events with a short, bounded capture. Validate retention and metadata as well
   as lost-event counters; file mode is a candidate, not yet validated.
2. Validate CPU running versus waiting and GPU duration against a small known
   workload with independent CPU/GPU timing. Check raw clock correspondence,
   boundary clipping and observer effects.
3. Only after that, collect one short unchanged-Quality scene and correlate
   presentation, CPU workers/readiness/waits and actual GPU work. Identify a
   specific delay on the frame-completion path before proposing an optimization.

Thread waits and GPU packet durations overlap. Summed worker timings are not
recoverable frame time. Missing/zero GPU attribution is never an idle-GPU claim.
The new decoder has not completed synthetic calibration; the profiler is **not
yet fixed**. Use a beep/spoken cue plus chat whenever player action is required.

Preparation is preserved on `codex/profiler-proof-20261130` at
`abeadf4d9db809279eed87bec69f587eb0f574a9`. The standalone D3D12 probe builds
and records independent GPU timestamp queries, CPU thread time and QPC anchors.
The bounded file-mode profile adds DXGI presentation events and broader GPU
scheduling/state coverage. WPR accepted its schema; that is not runtime
validation. Neither the probe nor the three-pass calibration has run yet.
Foxhound trials and the requested UI/foliage repairs took priority. Finish the
calibration cleanup review and the independent-result validator before using
this setup to declare the game's bottleneck.
