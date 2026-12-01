# Tiered memory: observed byte-range epochs

Experimental branch: `codex/tiered-memory-manager-20261129`.
Previous checkpoint: `bf3470b154c8a14813525579a3cbeed3c4b046cc`, named
`codex/rollback-tiered-provenance-20261129`. Previous live executable is the
preserved `3338eea3` upload-provenance build. Main and normal Quality are separate.
This is original local work; no external fork code is adapted in this stage.

## Problem and intended change

The previous street sample verified 570 watched-range delivery receipts during
a 20.55-second report window. All 16 ranges were nevertheless Unknown at the
five report points. Whole-buffer notifications, mapping-operation changes and
scan limits were combined too broadly to show which proof failed.

This stage scopes observed mutations and known GPU-write declarations to byte
ranges, and reports separate invalidation reasons. A change outside a watched
range should not persistently invalidate that range merely because both belong
to the same large buffer. Unknown/opaque extents remain conservative. The
same-flight writer check still matters because declarations precede capture.

No copies, uploads, baselines, dirty updates, GPU waits or landings are skipped.
No payload cache, tier migration or allocation policy is admitted. Complete
source versions, CPU/GPU writer coverage, current GPU content and reuse remain
**Unproven**. The new notification stability is not evidence that bytes are equal
or that an upload can be omitted. No FPS or memory-saving claim is made.

## Bounded implementation contract

Only the existing provenance observer enables the metadata. Epochs lazily arm
fixed slots for watched ranges in the cold interest path. Slot bounds and tokens
are immutable after publication; IDs are not recycled. There are at most 16 live
watched windows of at most 64 KiB. Metadata owns no payload or GPU resource.

Mutation hooks use checked relative offsets. Guest addresses are intersected
with the primary buffer before conversion. Invalid or overflowing bounds are
Unknown; valid empty ranges remain empty. Per-copy hooks use initialized atomic
metadata only: no new observer lock, heap allocation, mapping lookup or GPU call.
Only watched owners scan range slots, with a fixed scan width.

Owner-wide active guards protect concurrent writes and first-arm races.
Cold publication validates whole-owner epochs and activity; an arm raced by a
writer cannot make a captured receipt valid retrospectively. Existing scopes
can retry arm validation through later cold interest calls. Disjoint active
writers may still reject a capture temporarily; completed disjoint notifications
should not persistently invalidate a validated local range.

Store scopes cover ordinary copies, word-path pages, changed landing-echo pages,
per-page merges, placed copies, changed merge spans and individual landing
pieces. Read-only checks and already guarded delegation paths avoid redundant
outer guards where practical. Notifications can still be conservative and
numerous; a notification is not a count of changed bytes.

Reason masks separate active mutation, observed CPU/writer epochs, unknown
extents, same-flight writers, remapping during/after capture, odd revisions,
retirement, exhaustion, identity/arm failures, unsupported/partial layouts,
scan limits and publication/completion failures. Counters overlap. Range-local
notification stability is reported separately from the combined notification
and mapping checks. Those checks do not by themselves prove successful delivery.
Whole-owner counter differences are diagnostic comparison fields, not a local
stability predicate.

Dirty scanning is bounded and directed toward watched owners. Unrelated range
lists should not spend the watched-range budget. Omitted or unsupported work
must become Unknown rather than preserving stale latest evidence. UP_QUEUE
remains excluded, including a route change after capture; existing queue behavior
is untouched.

## Verification and machine constraints

For the Ryzen 5 7600, RX 7800 XT 16 GiB and 32 GiB RAM, keep the successful 2 MiB
sections and fullscreen 1440p Quality preset, with RT/FG and UP_QUEUE off.
No artificial 12 GiB / 8 GiB split is imposed. Tools and evidence stay on E:;
the warmed compiler cache, build snapshots, TEMP and save backups stay on D:.

Checks focus on range overlap, unknown/empty/overflow cases, concurrent writers,
arm races, exact identity, stale completion and bounded omissions. One short
live scene will measure notification locality and rejection reasons. It is
an opt-in diagnostic, not an FPS A/B or an overhead-free capture. No long driving
route is required for this metadata-only stage.

Evidence/helpers:
`E:/GTA6-VIctory-Data/experiments/tiered-range-epochs-20261129`.
Test launcher:
`E:/GTA6-VIctory-Data/launchers/Play-Tiered-Range-Epochs.ps1`.
Normal rollback:
`E:/GTA6-VIctory-Data/launchers/Play-Before-Tiered.ps1`.
All 28 latest normal Quality save files were backed up and hash-verified into
the separate test directory before validation. Implementation revision, checks,
build identity and live results are recorded as each completes.

## Offline checks

All 54 focused tests passed with the observer enabled and disabled, including
18 provenance models and two checked guest-address extent tests. Clippy with
warnings denied and compilation without diagnostics passed. Static challenger
review found no remaining blocker for this opt-in diagnostic stage. No gameplay
gain follows from these correctness checks.

Implementation commit: `ac67f9b9cd56f6b8b39cd3b61d0c0cd49e4e2dd5`.
Executable:
`D:/GTA6-VIctory-Builds/tiered-range-epochs-quality-ac67f9b9cd56-20261129-235127/victory.exe`.
SHA256: `D30273B2B43695B6AA053A671467B652226C7A1A99FFC13800DEFB37D0B55B1E`.
The import check passed; live results are recorded below.

## Street result

`STREET-TIERED-RANGE-EPOCHS-20261129` captured 30.52 seconds at the user-confirmed
still street view with correct graphics. The first of six source/provenance
reports is excluded; all five headline reports passed bounds and partition
checks. Raw evidence and both analyses are under
`runtime/diagnostics/20261129-235330` in the experiment directory.

Across the 20.73 seconds between headline report points, 525 watched-range
receipts were captured, published and historically delivered. There were 55
stale/superseded completions, 11 writer-tainted receipts and no failed Signals,
device-removal sentinels or pending-completion callbacks. These are overlapping
receipt observations, not unique GPU submissions or total traffic.

All reports watched 16 ranges. Local notifications were unchanged in six of
80 repeated report-point scope rows (0-2 per report). The whole-owner-changed /
local-range-stable comparison was zero: this sample establishes no observed
avoidance of a broad whole-buffer invalidation. The prior stage's zero stable
rows came from another run/selection and is not an A/B improvement baseline.

Overlapping cumulative reason-event deltas were 35 `later_remap`, five
`odd_mapping`, 33 `same_flight_writer` and 14 `writer_epoch`; `cpu_epoch` was
zero in that window. Mapping reasons refer to the global operation sequence,
not proof that a watched range itself remapped. Writer reasons block claims
about GPU-primary content; they do not automatically block the narrower CPU-WB
refresh hypothesis described below. None is an exclusive FPS bottleneck.

Current masks also contained 65 `unpublished`, six `fence_pending` and ten
`scan_cap` scope rows. `unpublished` includes watching/unobserved layouts, not
failed queue Signals; all 525 captured receipts in the event delta were
published. Report-point pending state differs from completion-callback counters.
Scan-cap state can persist from before the event window (its new event delta
was zero). Do not add these categories or equate them with lost frames.

The next proof target is a bounded exact-range source/mapping and WB-staging
certificate. Replace coarse mapping invalidation only after affected-range and
lifetime coverage is established; retain the existing gate on every uncertain
path. CPU-refresh reuse must still preserve authoritative GPU uploads. No copy
was skipped, no allocation was saved and no FPS gain was established here.

## Return to normal

At the user's request the diagnostic was closed normally, all 28 latest test
save files and the existing normal saves were backed up, and returned saves
were hash-verified. Normal Quality was restored **without launching a game**.
The preserved `c793e15f` executable and all rollback points remain available;
Main was not changed. See `quality-restoration.json` for the exact save manifests
and backup locations. No additional post-capture visual report was supplied;
the recorded visual evidence is the user's correct-graphics street confirmation.

## Narrower future reuse target, reference only

A separate source audit distinguishes skipping a CPU WB refresh from skipping
an authoritative GPU upload. For the eligible staging/primary family, unknown
shader writes to the primary need not block a proven unchanged CPU refresh
provided all original dirty notifications and GPU uploads still execute.
Suppressing those GPU overwrites previously caused the `send_changed` lighting
and geometry regression; this narrower proposal must retain them.

The smallest candidate is an entire ordinary `Shadow::copy` request after a
normal successful read, with a complete unchanged guest-source and WB-staging
certificate. Exclude holes/fallbacks, diagnostics, changes-only and the distinct
`take`/`take_landed` paths. Such a certificate is not implemented or proved.
Existing `copy_stale`/`nothing_new` already remove many unchanged-page copies,
so residual opportunity may be small. Comparing source against WB could avoid
stores but still reads source and adds WB reads; it cannot be sold as avoiding
the source read. This review does not authorize copy elision or another test.
