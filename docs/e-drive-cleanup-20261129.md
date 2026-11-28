# E: compiler-output cleanup, 29 November 2026

At the user's request, removed rebuildable Rust compiler output under
`E:/GTA6-VIctory-Data/build` only. E: free space increased from approximately
0.07 GiB to **28.98 GiB**, a measured **28.91 GiB reclaimed**. Filesystem free-space
change is the result; logical file-size estimates were higher.

Removed 36 `incremental` / `.fingerprint` directories and 8,913 cached dependency
files: compiled libraries/metadata, objects, dependency records, debug symbols
and hashed test executables. The plan estimated 31.78 GiB of logical output.
Full manifests and the per-target deletion journal are retained outside Git.

Preserved all game folders/assets, canonical saves and backup/test save copies,
shader caches, experiment logs/results, source/worktrees, checkpoints,
launchers, Rust/MSVC tools, installers and the E: pagefile. Every published
top-level runtime EXE/PDB and all dependency DLLs were retained. The current
warmed compiler cache and newest executable snapshots on D: were untouched.

Before deletion, literal absolute targets were limited to generated compiler
directories/files beneath the explicitly named build root. Reparse points and
active compiler processes were rejected. Targets were revalidated before
deletion; no other shell or broad drive-level deletion was used. No remaining
planned targets were found afterward.

After deletion, **243 protected file hashes matched**, including canonical save
files, the runtime profile, launch helpers and published executables/DLLs.
This verification preceded the intentional guide/state refresh. Main and
Confirmed both passed non-executing import checks: **five modules, zero missing
imports** each. Gameplay was not launched and no FPS change is claimed.

Main remains SHA-256
`9CCEED71D11C89064069658E3916B6DEEBCE40C94840D0B6B3EE70F40CCA8029`;
Confirmed remains
`E1BFA15AF99392FFA5315FADD543117019CBC4E5FBDACEA3EC81145683695B20`.

Evidence: `D:/GTA6-VIctory-Data/maintenance/e-drive-cleanup-20261129` contains
`plan.json`, `deleted.jsonl`, `result.json` and import-check records.
Read-only size inventory and the reviewed maintenance helper are under
`E:/GTA6-VIctory-Data/maintenance/e-drive-cleanup-20261129`.

Continue using the existing desktop build helper and warmed D: compiler cache.
Rebuilding with older E: target-directory helpers will regenerate removed
intermediates and consume space again. Their published executables remain
usable without recompilation.
