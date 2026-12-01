# Tiered memory manager: copy outcomes and writer attribution

Branch: `codex/tiered-memory-manager-20261129`.
Parent source checkpoint: `codex/rollback-tiered-demand-20261129` at `5cf77dd1`.
This follows [active copy-range observation](tiered-memory-demand.md), whose
fresh street retry identified 38-44 of 50-61 selected windows without reaching
the lookup budget. The next blocker is provenance, not broader prefix scanning.

## This slice

`copy_mapped_status` performs the existing copy and returns its observed outcome;
the old void `copy_mapped` wrapper discards it. The diagnostic, empty, destination
preparation, normal read/retry and sparse/piece fallback paths retain their byte
behavior, ordering and timing-counter boundaries. `WholeRead` means the normal
fault-safe read completed, not an atomic snapshot or a CPU/content version. That
read can use safecopy or ReadProcessMemory. A fallback can fill holes with zeros;
an unavailable destination may already have received a prefix.

The full requested-byte counter remains before copying. The sampled mailbox
publication now occurs after the attempt and the existing unconditional
`changed`/`card_changed` updates. Upcheck keeps its original piece operations
and reports `Diagnostic`. Sampling and packet generation therefore describe
finished attempts rather than the previous pre-copy requests. Both the queue
field and copy-status path are tested together because the field's meaning
depends on publication after the attempt. All transfers and landing remain eager.

One added evidence word records the outcome and observed window, declared-GPU-
write, unsized-ask and changes-only flags. It fits the existing 64-byte slot.
Role metadata is read only for the systematic sampled nonzero attempts, through
a callback with no heap allocation or retained references. No registry/VIEWS lock
is added to copy workers. Selected duplicates OR role bits; different outcomes
become `Mixed`, including uncertain+WholeRead. Merging still occurs after the
selection cap is full. Outcome counts partition selected probes; role counts
overlap and describe observations, not a complete access contract.

Schema 4 explicitly reports writer coverage, immutable upload version, main-
queue completion and reuse permission as `Unproven`. No absent flag means
read-only. A completed earlier read can legitimately resolve to a current mapping
hole. Source identity, request/probe overlap and a normal completed read do not
prove equivalent GPU data. No copying, memory placement or allocation admission
is removed, and no FPS gain or memory saving is established.

## Reuse contract and rejected shortcuts

The first eventual candidate is bounded to the SAME owner and SAME immutable GPU
primary. Staging is also that owner's merge baseline: `card_merge_relay` and
`land_card` exclude newer dirty/sent regions. Different owners sharing physical
section bytes may have different GPU histories. Cross-owner staging/mirror
sharing is outside this slice.

Do not enable general `SEND_CHANGED` or skip `card_changed` after an equal-value
CPU write. The pinned parent documents indirect-light loss and geometry
explosion: equal title/staging dwords can coexist with newer undeclared GPU
stores. Existing `nothing_new`, stale/ranged refresh, dirty unions and landed-
page comparisons already remove supported repeats. No new shortcut duplicates
those paths.

Required eventual token: owner nonce, primary lifetime ID, bounded byte range,
validated source/content generation, immutable upload snapshot ID, writer epoch,
queue identity/publication serial and actual main-queue fence value. Mapping
epochs and `Card::sent` are not content/completion proofs. Begin Unknown, and
seed only a supported immutable upload captured by `send::take`. Direct mutable
staging, event loss, overflow, unresolved aliases and unsupported writers remain
Unknown. The current slice does not generate these content/fence tokens.

Record queued state only after real successful main-queue publication. An upload
copy-queue fence alone is insufficient. Accept completion only for the matching
outstanding token and applicable actual fence; a newer CPU/GPU write, merge,
remap, replacement or upload invalidates the older token. An old completion
must never revalidate a newer state. Complete provenance still needs exact
equality to the actual uploaded bytes plus initialized/exclusive staging and
complete destination-writer coverage before transfer elision is permitted.

Relevant pinned-parent paths:

- `shadow.rs`: `gpu_writes` records declared writers; `writing` records submission
  ranges, including picked writes. Neither establishes a complete writer set.
- `memory.rs`, `host/place.rs` and `host/card_steps.rs`: by-address stores and
  internal copy/fill destinations require attribution or conservative taint.
- `picked.rs`: directly indexed writes can be discovered late; no declaration
  is not proof of no writer, especially with picked-write discovery disabled.
- `shadow.rs`: CPU refresh, `placed_copy`, `card_merge_relay` and `land_card`
  mutate staging/reference state. Copy outcomes cover only one of these paths.
- `host.rs`: `card_dirty`/`Card::sent` are planning provenance. `placed_copy`
  updates references after `card_before` has taken sends. Actual submission
  success and `Flight::fence`/main-queue completion are separate lifecycle points.
- `list::Detached`: recorded commands and retained uploads outlive recording;
  empty pending ranges or an observed completion cannot clear unknown writers.

A future gate must fail closed under delayed/resubmitted lists, overlapping
flights, failed reads/signals, internal copies, missed events, remap and owner
reuse, and completion after a newer mutation. If conservative attribution leaves
no useful family, reject that family rather than relax the contract.

## Preservation, checks and run

The original Quality and preceding demand executable/preset remain preserved.
The previous executable SHA256 is
`D8218FB64552F42E09357D12982319296B836D301495852A603B2E98CBE9B6F9`.
The user closed the game before save handling. All 28 latest demand-test saves
were backed up and hash/count verified into a separate test folder. No forced
close or original-save replacement was performed.

Evidence/helpers: `E:/GTA6-VIctory-Data/experiments/tiered-evidence-20261129`.
Warmed target, builds, TEMP and save backups remain on D:; tools/new evidence
remain on E:. Display remains fullscreen 1440p Quality / Series X, RT and FG off.
Desktop **Play VIctory Buffer Evidence Test.cmd** uses the separately verified
test executable. **Play VIctory Before Tiered.cmd** remains the frozen rollback.

Checks cover all outcome encodings/merges, complete and fallback native byte
behavior/redzones, unavailable destinations, diagnostic/empty ordering, coherent
mailbox evidence, callback sampling and conservative duplicate merge after caps.
Existing lifetime/range regressions, Clippy and non-diagnostic compilation remain
required. Validation, build/import and one short live role/outcome sample are
recorded separately. A test-only pointer annotation and reserved Rust field name
were corrected before successful validation; the first compile log is retained.

All 33 focused tests passed with observation enabled and disabled. Four native
copy-outcome tests and the two existing view/section-registry regressions passed.
Application Clippy with warnings denied and compilation without diagnostics
passed. Evidence: `validation.json`, `tests-on.txt`, `tests-off.txt`,
`native-copy-outcomes.txt`, `legacy-regressions.txt`, `clippy.txt` and
`check-without-diagnostics.txt`. Static review remains separate from executed
checks.

The separate executable built from
`f9f9aa9283b95684b70cb57598a9672f4a21e111` passed its import check:
`D:/GTA6-VIctory-Builds/tiered-evidence-quality-f9f9aa9283b9-20261129-224326/victory.exe`.
SHA256: `7710046CE1A1BC4976095B762DC2F2C500446EF11E86671E97CA7E70E8D07A50`.
## Live street evidence

`STREET-TIERED-COPY-EVIDENCE-20261129` captured 30.47 seconds at the user-confirmed
street, holding still with correct graphics. Visibility was requested, with no
independent image inspection. The first of six reports is excluded because its
attempt window can precede the hold; five later report windows form the headline.
Full evidence is under `runtime/diagnostics/20261129-224656`, including immutable
`capture-analysis.json` and `street-evaluation.json`.

Every report selected 50-55 probes from 16-18 owners. All selected outcomes were
`WholeRead`, and every selected probe had explicit-buffer role and whole-buffer
declared-GPU-write history. There were no window, unsized or changes-only flags.
The write-history flag is sticky and coarse: it does not prove a write occurred
during the capture or into that particular sampled range. No simple read-only
buffer family is established by this sample; read-only subranges remain possible.

Current mapping identities resolved for 41-47 probes, while 8-10 lacked trusted
covering view metadata. Since all selected attempts completed normally, these
current holes must not be reported as failed CPU reads. There were only 50-55
mapping steps, below the 1,024 limit. Source, reason-byte, selection, outcome and
role partitions matched, and all permission fields remained `Unproven`.
Published overwrites were 37-45 per report, so the samples remain biased and
partial. No FPS comparison, memory saving, copy elision or GPU ownership proof
was established. Core copies, dirty updates, uploads, baselines and landings
remain eager.

The next gate needs range-level, same-owner/same-primary provenance rather than
assuming an entire buffer is read-only. Bind immutable upload snapshot IDs and
writer/mutation epochs to successful queue publication and the matching actual
main-queue fence. Preserve Unknown/eager fallback on incomplete event coverage.

## Source-only cache alternative, parked

An immutable upload-SOURCE cache is a different hypothesis: retain every GPU
upload, dirty update, authoritative overwrite, baseline and landing, while
reusing an identical completed CPU upload packet. It therefore does not need
the destination-writer proof required for omitting GPU transfers. It still needs
exact ordered packing/layout and initialized-byte equality against WB reference
bytes at `send::take`, plus exclusive immutable lifetime. Do not compare by
reading WC/GPU-upload memory. A COM clone alone does not prevent `SPARE` recycling;
the minimal safe design moves one completed whole packet through cache, plan,
completion and back, with immediate fallback on a miss or in-flight packet.

Existing fusion-off normal Quality evidence at source
`d5aa61f298dfa6711e77f2b1c96cbe42c5ec62fa` gives 48 anchored `send::STATS` rows
in elapsed 10-60 seconds. Their arithmetic mean is about 20.621 MiB and
1.199 ms/frame for ALL `send::take` work, including packing/pool/worker overhead.
These rounded interval means are not frame-weighted, exclusive critical-path
savings or the separate baseline snapshot phase. The initial time filter lost
fractional seconds; the corrected derivation and superseded estimate are retained.

The review is reference-only and parked: exact-packet hit rate/comparison cost
are unproven, the observed opportunity is small, and additional WB proof storage
plus retained upload capacity must fit live RAM limits. Charge `Memory.size`
(minimum 8 MiB, rounded upward), WB capacity and in-flight retention. No cache
is implemented or admitted. This avoids another gameplay test without a stronger
cost/hit hypothesis. Full pinned paths, method and contract:
`E:/GTA6-VIctory-Data/reviews/upload-source-cache-20261129/result.json`.
