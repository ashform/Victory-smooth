# Tiered memory manager: range-aware observation

The next experimental revision is [active copy-range observation](tiered-memory-demand.md).
This page retains the earlier executable, checks and balcony evidence.

Experimental branch: `codex/tiered-memory-manager-20261129`.
This follows the [first accounting slice](tiered-memory-manager.md) and its
`BALCONY-TIERED-OBSERVE-20261129` finding: all 49 tracked projections had Unknown
sources. This revision changes metadata observation, with no copy elision,
memory placement, content-ownership inference or allocation admission.

## Mechanism and limits

Each eligible staging/primary pair registers scalar title address/length hints.
The five-second logger samples one immutable request set and its nominal widths,
releases the ledger lock, then resolves current mapping metadata. A projection
can retire during lookup; this is request-set accounting, not a resource lease
or an atomic census of all live allocations. The copy path only counts requests.

Backing identity remains section-registration lifetime plus physical byte offset.
Lifetime IDs are minted at registration and captured when views are mapped;
late registration or a reused handle cannot bless an older view. IDs are scalar
fields in existing section/view records, replacing the duplicate capped tables.
This adds eight scalar bytes per existing record, including when observe is off;
it is proportional to existing mapping metadata, not globally capped metadata.
Different handles to the same OS section remain distinct unless proven related.
Legacy alias, mapping, protection, section and resource operations are retained.
Malformed overlapping notifications invalidate older identity tags under the
existing write lock. That metadata work can visit overlapping records; the
normal nonoverlapping case only needs ordered-map seeks.

A buffer can have multiple ordered source fragments across different sections,
or separated by holes. Only source-contiguous, physically contiguous bytes in
the same section lifetime merge. Unknown reasons cover every unobserved byte;
zero-length invalid requests still carry a reason flag. Physical interval unions
are separate from per-projection logical bytes and nominal resource widths.
Neither overlap nor a matching identity establishes equal GPU content.

Observation work is bounded: 4,096 projection hints, 1,024 batch spans / 256 per
source, and 1,024 batch fragments / 64 per source. Gaps and rejected records also
consume traversal work. Rotation changes which source starts each report; it
does not guarantee full coverage during streaming. Every untouched suffix is
Unknown with its limiting reason. This keeps the successful 2 MiB section
preset rather than removing it to make observation easier.

Even/stable mapping checks guard resolution; a race discards all physical
identities and charges the request bytes to the race reason. No payload reads,
extra host maps, GPU waits or new MAPPING locks are added. Logger resolution
briefly takes the existing VIEWS read lock, so observer overhead is not assumed
free. Remap churn may still prevent a validated sample. Registration/source
identity remains distinct from CPU/GPU read/write versions and merge provenance.

## Preservation and validation

The original pre-manager Quality executable, preset and saves remain preserved.
Desktop **Play VIctory Before Tiered.cmd** still selects that frozen rollback.
The first tracker executable/profile/manifests remain in their original experiment
folder; its source checkpoint is `codex/rollback-tiered-observe-20261129` at
`905a98e2`. The new experiment uses a separately backed-up, hash-verified copy of
the first tracker's latest saves, prepared only after a normal game exit.

Evidence and helpers:
`E:/GTA6-VIctory-Data/experiments/tiered-ranges-20261129`.
The warmed compiler target, executable snapshots and TEMP remain on D:; tools
and new evidence stay on E:. Display/FSR/RT/FG settings are unchanged.
Build/import manifests pin the exact source and executable identity after build.
Desktop **Play VIctory Tiered Ranges Test.cmd** invokes
`E:/GTA6-VIctory-Data/launchers/Play-Tiered-Ranges.ps1`; it refuses to launch until
the build manifest exists and the normal import/identity checks pass.

Required checks cover distinct-section ranges, aliases, holes, reused/late handles,
remap revalidation, exact byte partitions, work/output caps, invalidation and
wide aggregate accounting, plus existing legacy mapping regressions. Use one
short familiar-scene smoke after focused checks. No paired FPS claim is planned.
Implementation validation, actual coverage and user visual reports are recorded
separately; no gameplay gain or memory saving has been established.

Static implementation and independent review are complete. Eighteen focused
tests are authored, plus two existing mapping/section-registry regressions.
The static review fixed wide aggregate accounting and stale identities under
malformed overlapping notifications; it is not a substitute for executed checks.

After the user closed the game normally, all 28 latest save files were copied
to a separate backup and isolated test data folder, with hashes/counts verified.
All 18 focused tests passed with observe mode enabled and disabled. The two
existing mapping/section-registry regressions passed. Application Clippy with
warnings denied and GPU compilation without diagnostics also passed.
Evidence: `validation.json`, `tests-on.txt`, `tests-off.txt`,
`legacy-regressions.txt`, `clippy.txt`, `check-without-diagnostics.txt` and
`save-preservation.json` in the experiment folder.

The separate executable built from
`486cfe537db43d39e9fe35a4abc560226c3b62b7` passed its import check (exit 0):
`D:/GTA6-VIctory-Builds/tiered-ranges-quality-486cfe537db4-20261129-213431/victory.exe`.
SHA256: `79B58202CA6FD79265ED265524E5FC8C566CB06EAD5B1C094C030D9FBD0339BC`.
Gameplay validation is limited to the short observation below.

## Balcony observation result

`BALCONY-TIERED-RANGES-20261129` captured 30.49 seconds / six metadata snapshots.
The user reported holding still at the balcony with correct graphics. Visibility
was requested but not independently verified. The game remained running.
Full evidence: `balcony-evaluation.json`, `capture-analysis.json` and the recorded
window under `runtime/diagnostics/20261129-213730` in the experiment folder.

The six snapshots show 47 projection hints: 5-6 fully resolved, one partial and
40-41 Unknown. Logical source coverage is 66,553,974-66,816,118 bytes
(63.47-63.72 MiB); its interval union within resolved section IDs is
60,622,244-60,884,388 bytes
(57.81-58.06 MiB). Logical overlap is 5,931,730 bytes (5.66 MiB) per snapshot.
These are identities/coverage, not saved memory, equivalent GPU payloads or
avoidable copies. Do not add their unions or overlaps across reports.
The 26 fragments per snapshot resolve to one backing identity. Multi-section
behavior passed focused tests; this gameplay window does not demonstrate it
across several resolved backing IDs.

Every snapshot reaches the 1,024-span work limit. Uninspected bytes charged to
that limit range from 501,868,956 to 619,785,308. Another 18,227,200-136,405,696
bytes have no covering trusted view record in the inspected portion (`hole`).
That label can include private memory or missing notifications; it does not
prove that Windows memory is unmapped. Counts and known/Unknown-reason byte
partitions match in all six captured blocks. No mapping-race reason appeared
in this window; this is not a streaming/race stress result.

Observed legacy population: 3,120 section records and 119,465-120,114 view
records, above the first slice's independent table limits. This supports the
embedded-tag design without establishing the exact causes of every earlier
Unknown. The earlier sample had 49 projections and only whole-buffer
creation-time resolution; this revision's partial coverage is a different
measurement definition, not a paired performance comparison.

Next: spend the same bounded observation work on ranges actually copied or
refreshed. Carry scalar projection owner/nonce and offsets in bounded samples,
then validate them against live mappings outside the copy path. Avoid raising
the walk limit blindly or calling uninspected ranges irrelevant. Before any
GPU mirror reuse, prove content versions, CPU/GPU writers and fence lifetime.
Eager copies and the 2 MiB consistency preset remain unchanged. Keep this stage
experimental; no memory saving or gameplay FPS improvement is established.
