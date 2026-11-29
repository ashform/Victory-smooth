# Coarse handoff-stage attribution

29 November 2026. Original local diagnostic on
`codex/diag-handoff-stages-20261129`, based on Main
`5642f8a5d2e817c2f12d87afc3be65cb84b4c0d7`.

The [preserved Main balcony sample](architecture-balcony-capture.md) measured
28.912 ms/frame with our queue empty while the submitting thread worked. The
next question is which preparation, landing or reset operations overlap those
gaps. This branch measures them; it is not an FPS optimization.

## What changes

`VICTORY_HANDOFF_TIMING=1`, in a diagnostics build, enables coarse consecutive
phase clocks in submission, relay landing and command-list reset. A separate
refresh-flush scope is nested. Reset phases distinguish deferred-data destruction,
reference clearing, scratch/batch returns, allocator Reset and list Reset.
Submission distinguishes settling, write-watch, refreshes, steps, snapshots,
card preparation, heap waits, sending and synchronous wait/copyback. Worker
classification separates the existing recycle helper, relay helper and other
threads. Other includes title and recording threads; it is not a single caller.

The existing queue-fence observer publishes idle/busy transitions to a bounded
atomic snapshot clock. Phases record elapsed wall time and overlap with that
observer's empty-queue clock. Writers remain serialized by the original clock
mutex. Timestamp acquisition occurs inside the atomic writer section so a
preempted writer cannot publish an older idle endpoint behind an accepted read.
Readers retry at most three times and report missing attribution instead of
waiting. Before the observer is seen, idle attribution is unavailable.

Fixed-size counters and cached thread classification add no GPU objects, markers,
per-draw samples, new thread or new GPU wait. Original queue order, snapshots,
merge/publication, list grace, resources and reset success/failure behavior remain
the same. Off takes no diagnostic timestamps; builds without diagnostics use
empty phase scopes. The disabled entry checks still have ordinary branch cost.

## Interpretation

These are wall clocks, including waits and scheduling delay, not CPU execution
time. Same-scope phases are consecutive within an invocation; worker invocations,
submission/reset/landing scopes and nested refreshes overlap. **Do not add the
rows as elapsed frame time or predicted FPS savings.**

Queue overlap is the existing observer's view of our own queue. Observer wake-up
delay and notification after submission affect it. It is not exact GPU-engine
inactivity, a dependency proof or proof that all that time can be removed.

The five-second report uses the same accumulated frame denominator as the
existing detailed statistics. A phase crossing a bucket boundary is charged
when it completes. Independent atomic counter exchanges may split a row at a
boundary; prefer multiple complete steady intervals. Missing fields distinguish
affected phase intervals from failed clock endpoints and whether an observer had
been seen. The parser excludes the first ten capture seconds and weights rows
by their reported frame counts. This still needs normal scene/user context.

## Validation and capture

Focused tests exercise monotonic idle time, zero-time startup, partial overlap,
bounded sampling during writes, transition retries, writer timestamp ordering,
missing attribution and clock clamping. An explicit scope-cost microbenchmark
reports diagnostic overhead separately from game performance. It excludes
cross-thread contention, queue transitions and logging. Clippy checks the actual
diagnostic library; exact results/source revisions are recorded with the build.

The short balcony sample used the original Series X/native-1440p settings,
without GPU_TIMING, full timeline hooks, A1/A2 or ReBAR experiments. Latest saves
from the previous isolated Main session were copied into verified seed/test data;
canonical saves, Main/Confirmed executables and the original profile are preserved.
No rendering optimization or recovered frame time is claimed from that capture.

Evidence and launch profile:
`E:/GTA6-VIctory-Data/experiments/handoff-stages-20261129/`. Build/compiler output
reuses D:, tools remain on E:. Preserve the diagnostic executable/manifest and
rollback checkpoint; Main stays unchanged until a demonstrated change is accepted.

Offline result: seven focused checks passed, including the explicit enabled
clock-cost case; Clippy passed. The single-thread synthetic cost was 88.8 ns
per two-phase scope, excluding transition/contention/logging costs. Parser
exclusion/actor grouping/frame weighting passed. Native build and five-module import check passed (zero missing). The isolated
diagnostic launched and the confirmed balcony capture is complete.

Checked native source: `cd8503102a9f70e78bdd8eb45fc114b7d3bcaec5`.
Executable SHA256: `1CB7D8262FF796039C3AEA12C537E3A1D779723640610C96688D2CDD9C16E7F3`.
Exact executable, import check and launch paths are in the evidence folder.

## Confirmed balcony result

12:59:30-13:00:30 IST, 60.192 seconds and 12 process samples. The user confirmed
the same balcony view, holding still, game visible and graphics correct. Zero
detected error, shader-error or counter-error samples. Phase rows below exclude
the first ten seconds: ten reported intervals weighted by 550 frames.

| Phase / actor | Wall ms/frame | Empty-own-queue overlap ms/frame |
| --- | ---: | ---: |
| Submit settling / other | 36.491 | 8.435 |
| Submit list steps / other | 15.119 | 8.055 |
| Nested refresh flush / other | 13.528 | 7.904 |
| Final refresh / other | 12.642 | 7.748 |
| Snapshots / other | 8.474 | 4.956 |
| Landing card results / relay helper | 13.933 | 4.159 |
| Landing PC results / relay helper | 4.807 | 3.062 |
| Deferred destruction / recycle helper | 5.903 | 3.030 |
| Native list Reset / other | 2.459 | 1.291 |
| Native allocator Reset / other | 2.052 | 1.126 |

These scopes overlap; settling includes GPU/result waits. The table does not
identify a sole cause or an additive savings budget. Reset costs are distributed
across helpers and other threads; no single dominant native-reset blocker emerged.

The full-minute renderer interval mean was 93.275 ms (about 10.72 FPS from that
mean), with 11,219 draws/frame. Submission preparation was 51.608 ms and relay
copyback 19.300 ms, with overlapping work. The queue clock estimated 35.925 ms
empty and 26.534 ms empty while the submitter worked. No same-build timing-off
control was run. The difference from the previous Main sample is not credited
as an FPS gain: this is measurement code with scene/run/observer differences.

## Next architecture slice

Final buffer refresh and snapshot phases are now concrete handoff leads. Source
review suggests a bounded final-phase job-fusion experiment before a full
asynchronous owner scheduler: eligible frozen snapshot ranges could share the
existing final-refresh worker batch, retaining the global completion barrier
before card preparation and submission. This is a proposal, not implemented.

First establish eligible bytes and owner/submission/baseline lifetime. Current
SNAPS entries are bare pointers. Prior-flight merges can change data and
baseline; snapshot storage may be recycled. Exclude unsupported alias, pending
flight, kept, inplace and card cases until proved safe. Arc ownership alone does
not establish immutability. Preserve original fallback and empty-final-flush
behavior; compare baselines byte-for-byte and include construction/worker costs.
Reject if coverage is negligible or shared memory bandwidth makes it slower.

The source review is preserved as `snapshot-next-design.md`; exact metrics,
hashes and limits are in `result.json` and the capture's `handoff-summary.json`.
The diagnostic remains unmerged. Restoration carries the latest isolated saves
only after normal game close and preserves the earlier canonical save directory.

Restoration completed: Main relaunched as PID 1364 with the coarse flag absent.
All 27 latest files were verified in Main's prelaunch save backup. The original
canonical directory is preserved at `E:/GTA6-VIctory-Data/experiments/resolution-1440p/data-before-handoff-stages-20261129-130635-791`.
A helper variable-name collision interrupted only the post-launch record update;
it was corrected and the running identity/save backup independently verified
without repeating either move or launch. Exact paths are in `restoration.json`.
