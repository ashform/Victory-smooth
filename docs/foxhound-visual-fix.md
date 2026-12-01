# Foxhound visual-correctness restoration

The user requested fixing Foxhound's visuals using our build. The first
isolated control restores our normal mirrored GPU-writeback behavior:
`VICTORY_WC_NO_BACK=0`. Foxhound already implements the required deferred
writeback path, so selecting it needs no source replacement or rebuild.

Profile branch: `codex/foxhound-visual-fix-20261130`.
Runtime source: `72949020a91cf3b940d874f2e1a623ad92364ea5`.
Reference: our Quality `c793e15fcac49e71cf6931051e470888f248642d` and
`docs/foxhound-visual-comparison.md`.
Evidence: `E:/GTA6-VIctory-Data/experiments/foxhound-visual-writeback-20261130`.

This changes only WC writeback relative to the preserved section-test preset.
Native 1440p, separate 4K UI, foliage repair, section cap, GPU copy steps,
omitted-shader list and texture budgets remain unchanged for attribution.
Persistent visual failures in the earlier driving run are retained; this
control is not a claim that all such failures share one cause.

The same pinned executable is reused, SHA256
`118D3FEA2C99D27D07972A2C67C85C428C58067973F5BE9DE2DA4AC750CE0C16`.
Its snapshot/build metadata are preserved. The new helper records import checks
in this experiment only. The shader/image cache is reused because neither the
binary nor translation settings change; this avoids another large E: copy.
Earlier graphics/native cache copies remain separate. Warm-up history is not a
matched performance comparison.

Thirty latest runtime files were copied and hash-verified against the existing
closed-session backup. New saves, logs, TEMP and LOCALAPPDATA are isolated.
The launcher makes another verified backup before starting the game.

Run after normal closure:

```powershell
powershell -ExecutionPolicy Bypass -File E:/GTA6-VIctory-Data/launchers/Play-Foxhound-Visuals.ps1
```

The original section preset remains available through `Play-Foxhound-Sections.ps1`;
the earlier graphics build through `Play-Foxhound-Graphics.ps1`. Latest progress
in this visual trial stays separate until a verified save return. No helper
forcibly closes a game.

The loader/import check passed. The user subsequently reported: "Affected
objects now look correct." A short gameplay capture contained 19 complete
reports over 19.86 seconds: 267 frames, 13.45 reported FPS, longest reported
frame 194.6 ms. All 20 WC reports showed zero declared skipped writeback;
the normal hash/compare path was active. No device error appeared in this
sample. See `visual-check-result.json` in the experiment folder.

This is a short visual pass, not a universal repair or matched FPS comparison.
The camera, route, object identities and warm-up were not independently matched
to the earlier failing drive. Declared WC ranges are not PCIe transfer bytes.
Earlier negative evidence remains in the catalog. Keep ordered-copy, alias and
lifetime correctness when adapting further code.

## Separate audio scheduling control

The user then reported crackling, gaps and repeated/stuttering audio, unlike
their experience with our Quality build. This symptom is distinct from the
older missing phone-speaker voice report. The normal log has no measured
underrun or audio deadline counters, so the cause is not confirmed.

A read-only thread snapshot showed the XMA decoder at normal priority while
relay and recording workers ran above normal. The decoder pumps with a 2 ms
park timeout, so delayed scheduling is a plausible lead on the six-core Ryzen
7600. It is not established by thread priorities alone.

The isolated `foxhound-visual-audio-20261130` preset removes only
`VICTORY_HELPER_PRIORITY=1`, matching our Quality preset's unset policy. Normal
writeback stays enabled. The same executable, cache, native resolution and
other settings are retained. Thirty latest files were backed up after normal
closure and hash-verified into separate saves; the launcher made another
verified backup. Its loader/import check passed.

The live control snapshot verifies relay and five recording workers changed
from relative priority 1 to 0. Submission remains 1 and the decoder remains 0,
preserving role-specific defaults. The user reports: "Audio smoother; visuals
still correct." This short pass does not prove the sole cause, long-session
stability or any performance effect. The first name probe incorrectly
required HRESULT zero; the corrected probe accepts any nonnegative success.
The incomplete startup snapshot is preserved and is not used as evidence.

Launch this separate audio control after normal closure:

```powershell
powershell -ExecutionPolicy Bypass -File E:/GTA6-VIctory-Data/launchers/Play-Foxhound-Visual-Audio.ps1
```

Roll back just the audio control with `Play-Foxhound-Visuals.ps1`, preserving
the visual fix. Original Quality and all earlier Foxhound presets remain
available. If this control does not help, the next bounded lead is the changed
XMA refill behavior: Foxhound makes it unconditional while our Quality has an
optional, default-off refill path. Foxhound does not currently recognize the
old refill flag; setting it cannot test that code. Do not copy the older audio
module wholesale or clear different status bits without checking the contract.
No new decoder implementation, GPU driver setting or optimization was added.
