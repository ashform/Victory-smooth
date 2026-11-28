# Borrowed code and experiments

Keep `docs/patch-experiments.json` current whenever adapting external code or
testing a preset inspired by another fork. Record the upstream URL and exact
revision, our implementation branch/revision, and whether the change is
reference-only, experimental, rejected, or accepted.

Record what worked, what failed or regressed, what remains unproven, and why.
Explain adaptations and next improvements for this machine: Ryzen 5 7600
(6 cores / 12 threads), Radeon RX 7800 XT (16 GB VRAM), and 32 GB RAM.
Distinguish CPU benchmarks, memory cleanup counters, memory savings, visual
reports, and measured gameplay FPS. Results from another GPU or a frame
generation preset do not establish an improvement on this machine.

Preserve the confirmed executable, launch preset, and saves before an
experiment. Use isolated save copies for comparisons. Keep tools, temporary
files, caches and experiment evidence on E: where possible. Change one
feature at a time, or document why settings must be tested together. Never
close a running game forcibly to switch presets.

# Desktop project guide

The user requested a persistent, plain-language desktop record. After branch
updates, merges, relevant fixes/commits, builds, comparisons or rollbacks, keep
`docs/project-state.json` and the experiment ledger current, then run
`scripts/Update-Project-Guide.ps1 -RepoPath D:/GTA6-xbox`. Refresh once more after
the final commit so the desktop shows the exact main HEAD. The output is
`C:/Users/ashu/Desktop/VIctory Project Guide.txt` (resolve Desktop through Windows
if it moves). Do not replace observations with claimed gains.

The guide must retain exact recovery commits, confirmed/current executable
identities, best-tested branch and evidence limits, biggest issues, promising
fixes, save/log locations and simple build/run instructions. User-facing local
launch/build helpers are preserved under `E:/GTA6-VIctory-Data/launchers` so a
source rollback cannot remove them. Keep original saves/executables and verified
backup behavior. Main's local launcher enables the merged descriptor batching;
Confirmed selects the broader-tested fallback. Build snapshots, compiler output,
save backups and TEMP currently use D:. Reuse that warmed compiler cache rather
than relocate it just because E: has space again; tools stay on E:. The dated
storage cleanup record in `docs/project-state.json` tracks current headroom.

# Bottleneck evidence and efficient work

Before reviewing a fork, branch or PR, consult the target/index fields in
`docs/bottleneck-samples.json`, then only relevant sample IDs and experiment
ledger entries. Do not reread whole logs or rediscover prior results by default.
Connect proposed code to a target, exact upstream revision, mechanism, AMD/32 GiB
adaptation and remaining uncertainty; remote FPS claims are not proof.

After meaningful captures, reviews, fixes or regressions, append concise evidence
and update affected targets/decisions/indexes. Preserve old contradictory samples
and source paths. Record build/settings, scene (driving, still, house, shop,
balcony or recovery), window, metric method, visual report and limitations.
Distinguish intrusive diagnostics, normal gameplay, user reports and synthetic
tests. Never add overlapping timings as FPS savings or equate working-set drops
with lower allocations. Refresh through `Update-Project-Guide.ps1`, which also
preserves a catalog copy outside Git. Reconcile a newer preserved catalog before
editing an older checkout; rollback must not replace newer evidence.

The user prioritizes token/time efficiency. Reuse evidence, read targeted diffs
and run the smallest meaningful changed-path checks. Do not repeat known no-gain
experiments without a changed hypothesis. Keep necessary build/correctness checks,
save backups and rollback. Default to one short relevant scene; reserve long
routes/repeated A/B for streaming/lifetime risks, material uncertainty or a
justified FPS claim. Documentation-only changes need no gameplay rerun.
