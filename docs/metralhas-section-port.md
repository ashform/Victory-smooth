# Section consistency fix on the supplied fork

Isolated integration branch `codex/experiment-metralhas-sections-20261129`,
reusing `E:/GTA6-VIctory-Data/worktrees/remap-sections`. Main remains on its
original runtime. The supplied fork was checkpointed without runtime edits at
`45a254a5a58cc2bcb37b30ae3964938f8216969b`; original source manifest SHA-256 is
`d26154d6ab89f5e17d0e9fc7b0886ef1a9a1bc9fab667ecd24715847508533fe`.
Its authentic upstream revision is unknown because the imported `.git` points
at an absent author worktree. Original source, executables and saves remain.

The user requested our consistency fix on this fork. The chosen change is our
accepted section-cap implementation at
`69543cd16e92b23feb9f854b684a90c0c3f2dee9` (existing recorded provenance:
fxceless PR1274). It reduced remapping stalls in our base, with user reports of
steadier driving. That result does not prove it helps this different memory
architecture or fixes missing faces/water.

The port adds opt-in 2 MiB backing sections for requests of at least 1 GiB,
preserving small allocations and known graphics/constant reservations. Page
numbers remain contiguous and opaque; each page retains its own section and
offset. All sections must exist before any page number is published; partial
failure drops created sections. Native checks cover boundary writes, mapped
aliases outliving freed page numbers, constant-heap preservation and compressed
DirectStorage writes across a section edge.

Adaptations are required: this fork commits page pools up front for its broader
direct-memory paths. Main's helper cannot be copied verbatim. The port retains
the fork's `POOL_COMMIT` behavior, fallback to reserved memory on commit failure,
and **actual per-section commitment** when registering each GPU-visible range.
Its existing section-heap admission/size lookups are converted alongside our
bounded section registry; the fork's heap-retirement path is preserved.
The registry lookup/cleanup change is coupled with the section policy because
thousands of sections would otherwise amplify the old linear registry cost.

There is a real tradeoff: `PORT_ALL` opens only ranges backed by one contiguous
section. Splitting a large pool can make more ranges use its existing copy
fallback. Watch direct-memory coverage, copied bytes and stalls together;
neither fewer mapping stalls nor lower working set proves higher FPS. Keep
the original fork's confirmed executable/profile for rollback.

First test changes only this memory policy and its required registry support.
Same Series X, 4K HUD / 1440p internal scene, FSR/FG/RT off, required readbacks
retained, original translation-worker count. Latest fork saves are copied and
hash-verified after normal close. A separate copy of its warmed cache avoids
repeating the initial cold-cache setup. FSR Quality is a separate follow-up,
not part of this consistency comparison.

Evidence: `E:/GTA6-VIctory-Data/experiments/metralhas-sections-20261129`.
The five targeted HLE checks passed in both committed and reserved modes,
and the GPU-side section-registry replacement/cleanup check passed. These are
native correctness checks, not gameplay FPS or lower-commit evidence. Clippy
completed with four warnings in unchanged fork code. The source checkpoint
`e3b64a7ac524667e305fa056ec2d8b51a037686a` built successfully and all five
modules passed loader checks with zero missing imports. Executable SHA-256:
`E2601E1A481939E562E57D2DAF6C288AD833529965CAE601738AC18D50D91A2E`.
The isolated test is launched; a confirmed driving/visual sample is pending.
No visual fix or gameplay improvement is established. This branch is not
merged or selected as our new base.

Build/run helpers are retained in the evidence folder as `build.ps1` and
`launch.ps1`. They use the dedicated source worktree, checked manifest and
isolated test profile. The generic Main launcher remains the preserved
fallback; the foreign build is not published as Desktop's Latest Build.

## Promising street result and preserved recovery point

The user reports the same street view is 3-4 FPS faster than Main, visuals look
better and Jason's missing face is gone. They then report no severe dips so far
during a short drive. This is positive user evidence for this combined build,
not a controlled gain or proof that the section cap alone fixed the face.
Cache warming, scene population and the fork's other changes remain confounds.
The distant sea has not been explicitly rechecked.

The 45.041-second capture saved nine process samples with no renderer/shader or
counter errors. It contains low-draw intervals (12-469 draws, up to 59.5 FPS)
mixed with gameplay. Do not use its raw mean reported FPS as a street result.
The five intervals above 5,000 draws report 11.3-12.8 FPS / 78.0-88.2 ms across
5,777-11,657 draws. Two 6k-band intervals have median 81.55 ms, but there is no
matched Main/control or repeated per-band comparison. These are reported
intervals, not frame-exact lows. Direct-memory coverage remains active around
810 MB. Private memory/GPU commitment is still high; no memory saving is proved.

The exact runtime is pinned by
`codex/backup-metralhas-sections-street-good-20261129` at
`e3b64a7ac524667e305fa056ec2d8b51a037686a`. Executable, preset and original
fallbacks are preserved; `good-street-recovery.json` identifies them. Desktop
`Play VIctory Metralhas Test.cmd` launches this isolated profile with its verified
save-backup behavior. Main and Confirmed shortcuts are unchanged. The branch
stays unmerged while this is the most promising current play candidate; the
Confirmed build retains broader route/shop comparison coverage.
