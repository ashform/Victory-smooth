# Problem-first gameplay diagnosis

30 November 2026. User direction: establish problems before implementing more
performance solutions. This plan does not enable an optimization or begin a
capture. Existing solution ideas remain hypotheses until a relevant diagnostic
gate is met. Planning source: `c5b5bdf880c13c79803cf797a6f04e1efb0701c6`.

## Questions to answer

| Question | Evidence needed | What would not answer it |
| --- | --- | --- |
| What delays completed frames? | Correlated frame boundaries, CPU thread work/waits, submission IDs, GPU queue execution and completion/landing. | Adding overlapping preparation, worker and readback totals. |
| Is GPU work waiting for CPU preparation, or is CPU work waiting for the GPU? | Ready/running/waiting CPU intervals, queue depth and dependencies for the same frame/submission. | Total CPU usage, GPU 100%, power draw, or an empty observed queue alone. |
| Are transfers/visibility expensive, and why? | Copy queue ranges/bytes and completion dependencies; distinguish CPU copy, GPU copy, readback wait and metadata work. | Treating all copy counters as physical PCIe traffic. |
| Does streaming or retention cause deterioration? | Labelled driving/interior/recovery windows, allocation/retained-capacity counters, private commitment, working set, GPU budget and I/O. | A working-set reduction, high shared GPU usage or system-wide paging by itself. |
| Which visual or audio failures remain reproducible? | Timestamped user symptom, location/action, resource/pipeline context when available, and a focused reproduction. | Error-free logs or one correct-looking scene proving all content is correct. |
| Is PCIe bandwidth saturated? | A supported traffic counter or appropriately scoped hardware measurement, linked to critical-path waits. | Logical bytes divided by broad preparation time; other PCs' throughput. Keep unknown if no valid measurement is available. |

## What we already have

- The current baseline is the preserved Quality executable from
  `c793e15fcac49e71cf6931051e470888f248642d`, fullscreen 1440p, FSR Quality,
  Series X, RT and FG off, light DRED. Keep its exact profile and executable hash.
- Existing external capture scripts collect five-second process/system/GPU
  samples and preserve renderer logs. Their renderer FPS values are interval
  averages, not individual frames or 1% lows.
- `crates/victory-gpu/src/timeline.rs` already supports bounded CPU spans,
  waits/wakeups, fence/submission events and GPU timestamps, with Chrome-trace
  JSON and a report. Reuse it; do not build another overlapping tracing system.
- Previous handoff/watch/copy captures and the bottleneck catalog remain valid
  within their documented builds/scenes/windows. Reuse their negative results.
- WPR is present at `C:/Windows/System32/wpr.exe`, version 10.0.26100. Its
  read-only profile inventory includes CPU, GPU, DiskIO, FileIO, VirtualAllocation
  and Audio. No ETW session was started during this preparation.
- PresentMon and Radeon GPU Profiler executables were not found on PATH/in the
  searched E: tools. That is not a full-machine inventory. No tool was installed.

## Two levels of recording

**Normal gameplay:** use the unchanged baseline. Record presentation frame
timestamps with a verified PresentMon CLI when ready, plus restrained process,
memory, engine and existing renderer counters. Timestamp every scene/symptom.
Keep full per-command GPU timing, fault stack dumps and detailed instruction
logging off. First validate process filtering and presentation mode; PresentMon
records presentation, not the completion of every internal game simulation.

**Focused bursts:** after a symptom or timing question is identified, record
roughly 5-20 seconds or a few relevant frames. Use WPR CPU/GPU scheduling and/or
the existing bounded layer timeline to align the CPU, queues and completion
events. Add allocation/copy/resource detail only for the question being tested.
Radeon GPU Profiler is a possible later pass if hardware-level shader/cache
stalls remain unclear. Do not start every profiler together by default.

Both levels have observer cost. Compare a short, repeatable trace-off baseline
with tracing on before using trace-mode FPS as representative. A noisy result
means overhead is unquantified. An intrusive capture remains diagnostic evidence,
not a normal-play FPS baseline. The earlier full-GPU-timing slowdown is retained
as evidence of why this distinction matters.

PresentMon, ETW and internal events should carry QPC/frequency correlation along
with UTC/IST and elapsed time. Do not align different profiler clocks by guessing
or silently combine samples from different runs. Record lost/dropped events,
counter failures, missing coverage and collection overhead.

## A first route of about 8-10 minutes

1. Finish loading/warm-up. Mark it separately so startup does not become a
   steady-state sample. Keep the game visible, with the normal settings fixed.
2. Remain at a repeatable balcony or street position for 60-90 seconds.
3. Drive a familiar route for about three minutes. Mark any hitch or visual change.
4. Enter Jason's house for about a minute, then a shop if convenient. Label the
   actual location and transitions; do not assume the same workload across rooms.
5. Return outside and remain still for 60-90 seconds to observe recovery.
6. Test a phone call only if available. Record whether dialogue, ambient sound
   and subtitles are present. The historical voice report is still unresolved.

This is a baseline/problem-discovery route, not an A/B improvement comparison.
Weather, time, population, movement and visibility can still change the workload.
Do not replay a long cutscene unless its artifact is reproducible and becomes
the specific target. Extend the route only for a retention/streaming question.

## Make it easy while playing

The first workflow can accept short chat markers: “driving”, “inside house”,
“FPS dip”, “graphics glitch”, “phone silent” and “outside again”. The recorder
must log the message-receipt time and any user-estimated onset separately;
the receipt time is not necessarily when the symptom began.

Optional dedicated hotkeys can later write the same marker schema without
Alt-Tab: scene transition, stutter, graphics, audio and stop-recording. These
hotkeys are proposed, not implemented/enabled. Check for game binding conflicts.
The stop action stops the recorder, never the game. Screenshots or short video
are optional supporting evidence with their own observer/visibility limits.

Each marker should include session ID, time/clock, event kind, scene/action,
symptom, source (user/hotkey/automatic) and uncertainty. Automatic triggers can
bookmark a slow interval; they must not invent a root cause or visual report.

## Setup and preservation gates before the first capture

- Preserve executable/profile identities and copy/hash-verify saves into an
  isolated session, retaining the original and verified restoration manifest.
  Never forcibly close a running game to prepare a test.
- Reconcile the preserved E: bottleneck catalog before editing evidence.
- Verify that the capture attaches to the actual launch PID, executable hash
  and process start. Require an explicit current launch manifest: the older
  Quality capture script's default still names a Performance-test manifest.
- Prepare a common session folder and marker collection. Existing ad hoc
  capture scripts are references, not a fully installed new recorder.
- Install/verify any additional portable tools on E: if needed. WPR is already
  present; starting a system trace may need elevation. Check for existing ETW
  sessions and never cancel someone else's recording.
- Verify frame capture/filtering and clock correlation. If raw per-frame data
  is absent, do not report percentiles or 1% lows from interval averages.
- Save logs, tool output and temporary evidence under
  `E:/GTA6-VIctory-Data/experiments/diagnosis-first-20261130/<session>`.
  Keep the warmed D: compiler cache and existing tools in place. Bound capture
  duration/buffer size and check storage headroom. Stop recording on limits,
  preserve partial evidence and leave the game alone. No full memory dump by
  default and no unbounded per-draw text log.

## What the report must deliver

Retain raw data and produce a short scene-by-scene report: frame distribution
where actually measured; CPU work versus waits; GPU execution/queue gaps;
copy/visibility costs with scope; memory allocation versus residency trends;
streaming activity; and timestamped visual/audio reports. Identify the exact
build/settings, scene, window, tool version and observation limits.

For each issue, record: observed symptom, repeatability, supporting sample IDs,
suspected mechanism, contradictory evidence, missing measurement and next
diagnostic. Use observed/suspected/supported/rejected classifications rather
than assigning invented probabilities. Select a solution only after a relevant
problem is supported; keep the previous guard-publication, tiered-memory and
fork ideas as deferred candidates.

## Recorder setup on 30 November

The common scripts now exist: `scripts/Start-Quality-Diagnostics.ps1`,
`scripts/Record-Gameplay.ps1` and `scripts/Mark-Gameplay.ps1`. Preserved copies
are under `E:/GTA6-VIctory-Data/launchers` so source rollback retains them.
The launcher verifies the existing Quality executable/FSR provider, hash-checks
an isolated runtime-data copy and uses the original normal-user game launcher.
Only the ETW recording helper is elevated. No rendering optimization changed.

PresentMon 2.6.0 portable CLI is installed under
`E:/GTA6-VIctory-Tools/PresentMon-2.6.0`. Its official release digest is
`b2a706bc6ad475749e3b7e3409263aa1e6906d45bdcf993f6dbc0f660188f1af`;
Authenticode verification reports a valid Intel signature. Light capture filters
the exact game PID and uses raw QPC, with input/GPU-duration tracking disabled.
The CSV may remain exclusively held until recording stops; growing file size
does not by itself validate its rows, which must be checked after closure.

The WPR profile is the local Windows 10.0.26100 GPU.Light export with both
collectors bounded to 64 buffers of 512 KiB: 64 MiB nominal buffers plus tracing
overhead, rather than the built-in profile's roughly 2 GiB. The exact XML,
hashes and original export are preserved under
`E:/GTA6-VIctory-Tools/diagnostics`. It runs only in short memory-mode bursts,
with a unique instance name. At most three gameplay bursts are allowed.

The active session is recorded in
`E:/GTA6-VIctory-Data/experiments/diagnosis-first-20261130/latest-session.json`.
Each session contains `setup.json`, preservation/launch/profile identities,
`events.jsonl`, `samples.jsonl`, presentation CSV, bounded ETLs and status/error
records. The ten-minute route starts only when a Start marker is received;
loading is separate. Recording ends automatically; the game is never closed.

Example marker (replace SESSION with the session path from latest-session.json):

```powershell
& E:/GTA6-VIctory-Data/launchers/Mark-Gameplay.ps1 -SessionPath SESSION -Kind Scene -Scene driving -Note 'User reports driving' -Source user_chat
```

Start begins the route, Scene labels a transition, Issue records a symptom,
Burst requests a 2-20 second trace, and Stop ends only the recorder. Add
`-SpeakText 'Please start driving now'` to an assistant stage marker for a beep
and spoken Windows prompt. The user requested audible notifications because
chat is not visible in-game. Speech-call success is recorded separately from
whether the user heard it. Hotkeys are still not implemented. A first PresentMon self-test initially rejected a normal
exit due to process-status retrieval; the corrected .NET process check and WPR
start/stop self-test passed before the game launched. Self-test ETL is not game
evidence. The first completed capture validates the CSV below. Observer overhead
and CPU/GPU critical-path attribution still need work; setup success is not a
performance improvement.

Primary tool references:
[WPR](https://learn.microsoft.com/en-us/windows-hardware/test/wpt/windows-performance-recorder),
[PresentMon](https://github.com/GameTechDev/PresentMon) and
[Radeon GPU Profiler](https://gpuopen.com/rgp/).

## First ten-minute discovery capture

Session: `E:/GTA6-VIctory-Data/experiments/diagnosis-first-20261130/20261130-101608`.
The unchanged Quality executable is from `c793e15fcac49e71cf6931051e470888f248642d`,
SHA256 `9060373B3E6C247744D566B511749D70EAEE3F5B79380C7EECBE863676A6BAE0`.
Series X, fullscreen 1440p, FSR Quality, RT/FG off. No optimization changed.

The route began at 10:18:49 UTC. All 10,456 presentation rows belong to PID
25540 and one swapchain; the last row is at route 599.997 seconds. QPC timestamps
are monotonic and match the CSV intervals. Pre-route loading is retained and
excluded from the route. There are 118 resource samples including pre-route;
route spacing averaged 6.36 seconds because the first recorder waited five
seconds after each counter query. The next recorder schedules from query start.

`Analyze-Gameplay.py` preserves every raw interval, then selects intervals outside
trace start/stop/merge windows with five-second padding and scene-boundary
padding. The table is presentation cadence in this discovery run, not a paired
FPS improvement or a simulation-speed measurement.

| User label | Selected intervals | Mean presentation FPS | Median / p95 interval |
| --- | ---: | ---: | ---: |
| Street, including unlabelled low-draw phases | 162.66 s | 13.17 | 74.65 / 96.38 ms |
| Jason's house, reported correct | 20.07 s | 12.81 | 77.09 / 85.80 ms |

The house has only three light resource queries. Driving was requested for
178 seconds but not separately confirmed; its 11.85 presentation FPS is kept
under `driving-requested`, not a verified driving benchmark. The final outside
confirmation was processed only 6.20 seconds before the deadline, leaving no
padded recovery sample. Scene markers timestamp assistant processing, not the
exact moment the player enters a room. Foreground/menu/loading state was not
independently captured. Low-draw observations in the street and travel windows
are retained, so these windows cannot establish a clean stationary baseline.

Useful observations:

- Game private commitment grew from 24.716 to 29.054 GiB; dedicated GPU usage
  grew from about 9.647 to 13.134 GiB. Different scenes, cache warm-up and observer
  effects remain mixed. This is a retention lead, not proof of a memory leak.
- The requested driving window averaged 7.50 logical CPUs busy, or 62.5% of 12
  threads. Its busiest compute engine averaged 93.2%, 3D 48.8%, and copy 1.84%.
  Engine times overlap; these counters do not establish an exclusive bottleneck
  or PCIe saturation.
- A 4.316-second presentation gap ended at route 117.891 seconds, about 14.5
  seconds after the first trace stop/merge returned. Low-draw phases, 731 MiB
  available RAM and later system page/file reads occurred nearby. Cause is
  unresolved; a five-second exclusion cannot guarantee observer effects ended.
- The user reported correct street/house graphics and no new outside graphics
  or audio problems. Old intermittent cutscene/shop artifacts and phone routing
  were not deliberately reproduced.

Both approximately 11-second ETLs report zero lost events in `tracerpt` (727,457
and 700,720 events), with partial schema decoding warnings. Offline PresentMon
recovered only four/two rows with unknown applications, zero swapchains and
zero GPU durations. Those durations are unusable, and do not indicate an idle
GPU. Per-thread scheduling, queue gaps and GPU execution critical paths remain
unresolved. The next gate is a validated decoder/provider configuration and an
observer-cost check, before choosing an optimization. Try the preserved ETLs
first; another ten-minute route is not required to inspect them.

The initial recorder stopped its own PresentMon session at the deadline but
left a stale recording status. Native stderr likely aborted PowerShell's final
status write; the original exception was not captured. The original status and
capture-version scripts are preserved. The repaired cleanup passed a bounded,
uniquely named self-test on Windows PowerShell 5.1; it never targets the game or
other PresentMon sessions. Future marker cues support optional speech.

The user closed the game normally. All 28 runtime files, including 24 files
under save folders, were returned to normal Quality after backing up both
versions and verifying hashes. The game was left closed. The restoration
manifest is `quality-restoration.json` in the session; backups are under
`D:/GTA6-VIctory-Backups/saves/return-from-diagnosis-first-20261130-160906`.

Use `result.json` for findings and remaining questions, `analysis.json` for all
scene metrics and coverage limits, and `events.jsonl` for timestamps. Reanalyse
the closed session with:

```powershell
python E:/GTA6-VIctory-Data/launchers/Analyze-Gameplay.py E:/GTA6-VIctory-Data/experiments/diagnosis-first-20261130/20261130-101608
```
