# Tiered memory manager: active copy-range observation

The next experimental slice is [copy outcomes and writer attribution](tiered-memory-evidence.md).
This report retains the preceding request-sampler executable and evidence.

Branch: `codex/tiered-memory-manager-20261129`.
This follows [range-aware observation](tiered-memory-ranges.md) and sample
`BALCONY-TIERED-RANGES-20261129`: all six reports hit the 1,024-span work limit
while identifying about 63.5-63.7 MiB of whole-buffer prefixes. This stage spends
the same bounded resolver work on recent ordinary copy-request ranges.
Copying, GPU placement, content ownership and allocation admission are unchanged.

Enable with `VICTORY_TIERED_MEMORY=observe` and `VICTORY_TIERED_DEMAND=1`.
Without the demand flag, the whole-projection observation path remains available.

## Mechanism and evidence limits

The existing full requested-byte counter stays intact. A systematic one-in-64
sample of nonzero requests publishes scalar owner/nonce, relative offset/length,
probe ordinal and report generation. These requests occur before knowing whether
the CPU copy succeeds or needs a fallback; they are not completed traffic.

The mailbox has 32 banks with 16 fixed slots each. Producers make one slot-claim
attempt, can replace a published sample, and drop a sample if its slot is busy.
They do not wait, spin, allocate, query mappings, read payloads, retain resources
or acquire the registry/VIEWS locks. Slot publication/read ownership prevents
mixed payload fields. Generation changes expire delayed older samples and retain
future samples for the next report; exhaustion disables sampling rather than
reuse a generation. Queue and counter boundaries remain approximate.

The logger drains at most 512 packets before taking the registry lock. It rejects
retired/replaced owners, invalid request bounds and overflowing/out-of-range
probes. It deduplicates the same owner/nonce/window but retains distinct owners
that alias the same VA. At most 256 windows of up to 64 KiB are selected; an
ordinal rotates the window within the recorded request. Rotating drain order
reduces fixed-bank selection bias without guaranteeing uniform or full coverage.
No whole-buffer scan is substituted when the mailbox has no eligible requests.

After releasing the registry lock, the existing resolver and post-lookup mapping
checks apply. Its 1,024-span/1,024-fragment batch limits remain unchanged. Reported
identities describe the CURRENT mappings of recently requested virtual ranges.
Mappings may differ from those at the earlier request time; these are not
copy-time physical identities or CPU/GPU payload versions. Copy elision and mirror
reuse still require complete writer, reader, merge and fence proofs.

Schema 3 separates registered projection count/nominal widths from selected
source-request/probe counts. Full/partial/Unknown counts and reason-byte coverage
describe only those selected probes. Original request bytes associated with
selected probes are separate from probed bytes and full request-counter traffic.
Do not extrapolate sampled coverage, overlap or saved bytes to all traffic.
Different windows from the same owner may overlap; this overlap does not establish
cross-projection aliases or duplicated GPU mirrors. Do not compare it directly
with the earlier whole-hint overlap. Systematic sampling and overwrites favor
recent/frequent calls and may miss periodic call families; never scale sampled
bytes by 64 as a traffic estimate.
Systematic sampling, overwrites, busy drops, expiry, deduplication, selection caps
and resolver caps all limit the evidence. Observer overhead remains unmeasured.

## Preservation and validation

Main and the normal Quality executable/preset/saves remain preserved. Desktop
**Play VIctory Before Tiered.cmd** still selects the frozen original rollback.
The previous range-aware executable is preserved at its existing immutable
snapshot, SHA256
`79B58202CA6FD79265ED265524E5FC8C566CB06EAD5B1C094C030D9FBD0339BC`.
Source checkpoint: `codex/rollback-tiered-ranges-20261129` at `393393e0`.
Its build/profile/state manifests were copied before preparing this stage.

No game process was present at preparation; its exit cause was not confirmed.
No forced close was performed. All 28 latest range-test save files were backed
up and hash/count verified into separate test data. Evidence/helpers:
`E:/GTA6-VIctory-Data/experiments/tiered-demand-20261129`.
The warmed compiler target, builds, TEMP and save backups stay on D:; tools and
new evidence stay on E:. The display preset stays Series X / fullscreen 1440p
FSR Quality, with RT and frame generation off. Shader cache is reused.

Desktop **Play VIctory Active Memory Test.cmd** uses
`E:/GTA6-VIctory-Data/launchers/Play-Tiered-Demand.ps1`. It refuses to launch until
a separately hashed executable passes the import/SDK/preset checks.

Required checks cover coherent concurrent slot publication, busy/drop/overwrite
behavior, old/future generations and exhaustion, probe geometry, owner/nonce
retirement, invalid bounds, deduplication, alias owners and selection bounds.
Retain the existing range/lifetime checks, two legacy regressions, Clippy and
compilation without diagnostics. One short familiar-scene smoke will measure
probe usefulness and visual reports; no paired FPS claim is planned.
## Validation

All 28 focused tests passed with demand observation enabled and with the flags
disabled. The two existing mapping/section-registry regression checks passed.
Application Clippy with warnings denied and GPU compilation without diagnostics
passed. The independent static review found no remaining blocker; it remains
separate from executed tests and gameplay evidence. The optional demand flag is
initialized before publishing a lease so its first environment/OnceLock lookup
does not occur on a copy worker.

Evidence: `validation.json`, `tests-on.txt`, `tests-off.txt`,
`legacy-regressions.txt`, `clippy.txt`, `check-without-diagnostics.txt`,
`save-preservation.json` and `static-review.json` in the experiment folder.
The separate executable built from
`93fb630f89b6db0b6b3a2e1ae67b1d3822f8e409` passed its import check:
`D:/GTA6-VIctory-Builds/tiered-demand-quality-93fb630f89b6-20261129-220425/victory.exe`.
SHA256: `D8218FB64552F42E09357D12982319296B836D301495852A603B2E98CBE9B6F9`.
Gameplay evidence is limited to the short street retry below.

## Street retry result

The user requested a fresh capture after moving. The first 30.54-second window
is preserved as `STREET-TIERED-DEMAND-MOVED-20261129` with a movement/retry
annotation; its raw data is not used for the still-view headline. Movement timing
was not independently established.

Fresh sample `STREET-TIERED-DEMAND-RETRY-20261129` recorded 30.49 seconds at the
user-reported street. Stillness/visibility were requested again. The user had
reported correct graphics in this same run; there was no independent inspection.
The first of six reports is excluded because its recent-request window can
precede the new hold. Five subsequent report windows form the headline.
Evidence is under `runtime/diagnostics/20261129-220821`, including immutable
`capture-analysis.json` and `street-evaluation.json`.

Per headline report, 50-61 selected probes from 11-18 owners yielded 38-44 fully
resolved windows, no partial windows and 11-17 Unknown windows. Identified bytes
range from 2,490,368 to 2,883,584 (2.375-2.75 MiB). The only Unknown reason was
absent covering view metadata (`hole`), 532,672-917,248 bytes; private memory or
missing notifications remain possible. One backing ID was resolved per report.

Only 50-61 of the permitted 1,024 mapping steps were used. No resolver or probe
selection cap was reached. Source counts, reason-byte partitions, selection
partitions, probe bounds and source unions matched across all five headline
reports. No busy drops, expired samples, stale owner/nonce or invalid bounds
appeared in these reports. Published overwrites were 39-53 per report, so these
remain biased recent-tail samples. This does not test streaming/lifetime churn.

Request-window overlap was 262,144-524,288 bytes (0.25-0.5 MiB), including possible
same-owner overlap; it is not proven mirror duplication or avoidable traffic.
The earlier whole-hint balcony scope is different. Neither fewer lookup steps
nor the current selected coverage establishes a gameplay FPS improvement,
observer-time saving, avoided bytes or memory saving. Copying remains eager.

Next: attribute identified active ranges to buffer roles and CPU/GPU writers,
readers and fences. Design one narrow versioned-mirror eligibility path with
the existing eager fallback, leaving unknown/private ranges on fallback.
Current mapping identity and request overlap alone cannot authorize reuse.
