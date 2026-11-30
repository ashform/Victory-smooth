# Tiered memory: upload-delivery provenance

Experimental branch: `codex/tiered-memory-manager-20261129`.
Previous evidence checkpoint: `6c832222d526a80dce0b454363f88aaec2845778`,
also named `codex/rollback-tiered-evidence-20261129`.
This is original local work, not borrowed fork code.

## Purpose and limits

The street copy-evidence sample found 50-55 selected completed CPU reads per
report, all with coarse declared GPU-write history. Those flags do not identify
which subranges changed. A successful CPU read or completed upload cannot prove
that the GPU buffer still contains those bytes after later work.

This stage records an immutable upload's delivery separately from observed
freshness. It does not implement a cache, skip transfers, move allocations,
change dirty tracking, or establish current GPU content. Complete source and
CPU/GPU writer coverage remain **Unproven**. There is no FPS or memory-saving
claim. The source-only packet cache reviewed earlier remains parked because its
measured opportunity was small and its comparison economics were unproven.

## Bounded observation

`VICTORY_TIERED_PROVENANCE=1` additionally requires the existing observe and
demand flags. With it off, projections do not allocate shared epoch metadata.
With it on, existing projection leases share metadata only: owner, nonrecycled
nonce, primary lifetime and observed mutation/writer epochs. No GPU resource,
payload, section, mapping or Shadow is retained by the provenance ledger.

After the existing registry and mapping locks are released, fully mapped,
single-fragment WholeRead demand probes may nominate at most 16 sticky windows,
each at most 64 KiB. Duplicate uncertain copy outcomes revoke nomination.
Retirement/replacement invalidates the old owner metadata. Scope and snapshot
identities must not be recycled on overflow.
Each upload observation scans at most 256 dirty owners and 1,024 ranges;
overflow invalidates observations without changing the original upload.

The immutable upload capture brackets the actual source packing, including
short-run values and worker copies. A watched window is attributed only when
the supported upload layout covers it fully. Direct mutable staging and
unsupported or partially covered layouts remain unknown. Capture metadata
stays attached to the exact upload packet and CardPlan.

The record uses successful publication of the actual main-queue Signal and
that fence's completion, including relay, late and synchronous paths. A
copy-queue fence alone is insufficient. Failed Signal, a pending fence and the
device-removed completion sentinel cannot report delivery. A late completion
cannot revive a newer, superseded, retired, remapped or tainted observation.
The queue tag assumes this process's existing singleton Host/fence lifetime;
device recreation is outside this stage's supported observation contract.
The optional UP_QUEUE route is excluded from receipt attribution: its existing
CPU fallback after a failed queue Wait does not validate the fallback HRESULT.
The observer leaves that queue behavior untouched, marks the source unsupported,
and discards receipts even if the route changes after capture. This test preset
explicitly keeps UP_QUEUE off.

Known mutations use conservative whole-owner invalidation. RAII writer scopes
cover ordinary refresh, word-run taking, landing echo, merges, placed copies and
card landing. Declared/submitted writes and known opaque-store paths taint
observations. These are observed paths, not proof of exhaustive writer coverage.
Mapping-operation epochs are coarse observations, not content versions; an
unrelated map change can invalidate a receipt.

## Machine and verification

For the Ryzen 5 7600, RX 7800 XT 16 GiB and 32 GiB RAM, bound work and memory
before introducing any retained payload cache. Keep the successful 2 MiB
streaming sections and fullscreen 1440p FSR Quality preset, with RT and FG off.
No 12 GiB VRAM / 8 GiB RAM split is enforced. Normal Main and Quality builds
and their source checkpoints remain available.

Focused checks exercise completion ordering, stale identities, writer/mutation
races, unsupported layouts, retirement, limits and exhaustion. The short live
smoke checks whether real upload publications/completions are observed and
whether graphics remain correct; it is not an FPS comparison. No long route or
repeated A/B is required for this observational stage.

Evidence and local helpers:
`E:/GTA6-VIctory-Data/experiments/tiered-provenance-20261129`.
Latest test launcher:
`E:/GTA6-VIctory-Data/launchers/Play-Tiered-Provenance.ps1`.
Preserved normal Quality launcher:
`E:/GTA6-VIctory-Data/launchers/Play-Before-Tiered.ps1`.
Build identity, checks and gameplay outcome are recorded separately in the
experiment manifests and project guide as each completes.

## Validated build

Implementation commit: `3338eea370c23266293245a58fd7050bc7e56505`.
All 43 focused tests passed with observation enabled and disabled. Clippy with
warnings denied and compilation without diagnostics passed. Static challenger
review found and resolved the cached mapping-revision race and UP_QUEUE support
gap described above. The two initial lint findings and final check logs are
retained with the experiment evidence.

Executable:
`D:/GTA6-VIctory-Builds/tiered-provenance-quality-3338eea370c2-20261129-231934/victory.exe`.
SHA256: `181FFA6E87A00CD6B302917421A9A538626DED00714E6B88F72C63BA9702EDF7`.
The import check passed. Offline correctness is not a gameplay performance
result.

## Street result and restoration

`STREET-TIERED-PROVENANCE-20261129` records a 30.52-second requested-still street
sample. The user reported correct graphics and no new graphical problems.
Six source/provenance reports were captured; the first boundary reports are
excluded, leaving five headline reports. All bounds and partition checks passed.
Raw logs, manifests and both analyses remain under
`runtime/diagnostics/20261129-232132` in the experiment directory.

Across the 20.55 seconds between the first and last headline reports, the
cumulative counters increased by 570 captured, 570 published and 570 delivered
**watched-range receipts**. One upload packet/submission can contribute several
receipts; these are not 570 unique GPU submissions or an estimate of total
traffic. There were 56 superseded/stale completions, 21 known-writer taints and
no failed Signals, pending-completion observations or device-removal sentinels.
These overlapping categories must not be added as independent savings.

All five reports retained 16 watched windows. Their sampled current statuses
were `unknown_notifications_changed` or `observation_limit`; none had unchanged
observed notifications at report time. Whole-owner epoch notifications can
invalidate a window even when some other bytes changed, and entering a mutation
scope is not proof of changed bytes. The global dirty-scan cap also discards
provenance conservatively. This validates delivery wiring and stale-record
rejection, **not** current GPU content or a safe copy-skipping opportunity.

Next, distinguish invalidation reasons and narrow observed mutations to the
overlapping watched byte ranges, keeping bounded work and eager fallback.
That may reduce false invalidations; it still needs complete source/writer
coverage before any transfer elision can be admitted. No FPS or allocation gain
was measured in this stage, and no change was merged into Main.

After the user's normal close, all 28 latest test save files and the preexisting
Quality saves were backed up, and the returned files were hash verified.
Normal fullscreen 1440p Quality was relaunched from the preserved `c793e15f`
executable with tiered observation, RT and FG off. Details are in
`quality-restoration.json`; the experimental build remains available separately.
The normal window was subsequently closed: its log shows clean title suspension
and termination at 23:23:57 IST. It was left closed; this was not a crash or a
forced process termination.
