# Main balcony capture and early timeline leads

29 November 2026, Asia/Calcutta. User confirmed the balcony and correct graphics;
character/camera stillness and game visibility were requested. No new shader
artifact was reported. This is the preserved Main executable, not A1 or A2 code.

Executable SHA256:
`9CCEED71D11C89064069658E3916B6DEEBCE40C94840D0B6B3EE70F40CCA8029`;
runtime source `9ff015f77dbe2be07443794e23a4cf6fbd9c3330`.
Series X/native 2560x1440, original 4 MiB windows, 2 MiB sections, listed raw
twins, separate HUD and descriptor batching; light DRED; GPU_TIMING and both
architecture prototypes off. Canonical saves were copied and verified into an
isolated seed/data directory. The game remains on those isolated saves.

## Confirmed balcony sample

12:18:38-12:19:38 IST, 60.097 seconds, 12 process samples. Renderer statistics
are logged interval averages, not individual frames or 1% lows.

| Measurement | Mean | Meaning and limit |
| --- | ---: | --- |
| Renderer frame interval | 105.342 ms, about 9.49 FPS from mean interval | Rounded reported FPS averaged 9.533; different averaging methods |
| Draws/frame | 11,267.75 | Scene workload reference, not the old street baseline |
| Submission preparation | 56.408 ms | Overlaps other work; not all avoidable |
| Relay result copyback | 21.992 ms | Normal sample, distinct from old intrusive 44.32 ms |
| Host queue with nothing queued | 46.279 ms/frame | Existing fence-observer estimate for our queue, not total GPU utilization |
| Of that, while submitter worked | 28.912 ms/frame | Evidence of a preparation/landing handoff opportunity, not proven recoverable time |
| Submitter waiting for GPU | 36.782 ms/frame | Overlaps the queue and other clocks |
| Find write-watch ranges | 0.646 ms/frame | Metadata scans alone are not an obvious large frame-time fix |
| List steps / refresh / snapshots | 33.782 / 17.288 / 8.818 ms | Nested/overlapping aggregates; never add them as savings |
| All-thread recording | 268.283 ms/frame | Worker totals, not serial elapsed frame time |
| Private / working RAM | 27.751 / 22.200 GiB | Allocation commitment differs from resident working set |
| Dedicated / shared GPU memory | 11.720 / 7.422 GiB | Driver counter categories; not additive GPU pressure proof |

Zero detected error, shader-error or counter-error samples; zero pipeline
compilation wait/being-made. Disabled builder-stage drops remain a feature gap,
not new compilation stalls. System paging counters cannot identify game-only
pagefile thrashing. Observer overhead was not measured against a no-timeline
launch, although both short trace windows had ended before this sample.

This is a new normal-scheduling balcony reference, not an improvement/regression
comparison against a fixed prior balcony scene. No isolated bottleneck is proven.

## Short timeline leads: scene not independently confirmed

The automatic three-frame windows triggered at 12:16:18 and 12:17:17, before the
explicit balcony confirmations available for the one-minute sample. They use
normal scheduling with full per-draw GPU timing off, but import hooks and sample
collection still add observer cost. Keep their location uncertain and do not
attach their causal numbers to the later confirmed balcony sample.

The 120-second window reports 104.4 ms/frame over three frames. Its reported
chain includes 38.13 ms card submissions, 8.49 ms jobs for other threads,
6.54 ms list reset, 4.46 ms landing jobs and 4.00 ms copy refresh per frame.
These are a profiler's causal reconstruction over a tiny window, not independent
optimization budgets or a GPU-pass attribution. The 60-second window differs
and includes substantial work outside named spans. Both raw reports are kept.

One trace file contains long-lived spans beginning before that three-frame
window; use the report's bounded frame summaries, not sums over all raw events.
No lost events were reported, which does not establish complete attribution.

## Decision

Preparation/result handoff is now a better-supported local target than another
tiny lookup toggle. Split the actual preparation/landing/reset stages before
choosing a rewrite. Reset includes synchronous Deferred/reference destruction,
pool returns and driver allocator/list reset; the current scope does not
distinguish them. The existing relay already recycles work, so moving cleanup
to another thread alone is not automatically a new architecture or a win.

A1 had zero eligible cached compute candidates in its first class. A2 passed
correctness checks but not its single-use CPU cost gate. Neither was deployed.
Preserve those negative results and the existing stable runtime.

Evidence root:
`E:/GTA6-VIctory-Data/experiments/architecture-trace-20261129/`.
Confirmed capture: `runtime/diagnostics/20261129-121838/summary.json` and raw
logs/process samples. Earlier `timeline.60.*` and `timeline.120.*` have separate
scope. `result.json` pins hashes, settings, metrics and these interpretation limits.
