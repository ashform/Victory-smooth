# Combined renderer experiment, 28 November 2026

The user requested one branch containing compatible experiments and promotion of
the verified tree repair. Main is now `08648095c24354a42943afe045f338ab97322647`:
its runtime code matches confirmed graphics commit
`34874805ba4e28d3af54d53ee6158d6f8b4e13df`. The tree repair and 1440p HUD fix
are on main; unrelated performance experiments are not. The old main is retained
as `codex/backup-main-before-tree-20261128` at `72acd508`.

The integration branch is `codex/experiment-combined-20261128`, created from
that main. Its six merges are recorded in
`E:/GTA6-VIctory-Data/experiments/combined-20261128/integration.json`.

| Branch | Implementation | Included behavior |
| --- | --- | --- |
| `codex/perf-view-lookup` | `3c574a52f57e217bf8af70c2de7fe7959bea90b2` | Separate placed-shape lookup from resource-view churn; always active in this binary |
| `codex/perf-upload-diff` | `ec754cb5d152952e2b1721855410f763315b1017` | Equal-prefix/AVX2 changed-word detection with scalar fallback; always active |
| `codex/perf-refresh-setup` | `29377f724696619252e9e52039e89a8b0e8cd800` | Skip repeated asking setup only while the journal already holds the submission's asking |
| `codex/perf-refresh-coalesce` | `791bbc1fd9b83f2bd21e997f00ac7ae01a73e792` | Join touching refreshes of the same shadow without crossing ordering boundaries |
| `codex/perf-allocator-trim` | `9cc10beaf99f2a9c9b25a71ede94262d97cd8d5a` | Trim completed idle allocators/lists and spare scratch |
| `codex/perf-refresh-summary` | `0c90ade7d6c113a1e52c75ddcd7b0f76b3540772` | Prove a refresh unchanged with journal group maxima; exact fallback otherwise |

Combining is justified here by the explicit user request to test cumulative
effects. Individually, these branches have not established a meaningful game
FPS gain. Synthetic speedups, smaller cleanup counters and 0.1-0.2 FPS phase
differences do not add up to a predicted frame-rate improvement.

The only merge conflict was the experiment ledger. The resolution retained all
ten final historical outcomes and the accepted graphics statuses from main.
There were no runtime source conflicts. Known wait-removal regressions, DRED
variants, smaller buffer-window presets, and untested new fork changes are
excluded. Buffer windows stay 4 MiB with tails off; physical sections stay
2 MiB. Existing tree/HUD fixes, native 1440p Series X, render scale 1.0, light
DRED, and normal six-core preparation settings stay enabled.

## Validation and first-attempt failure

The first full renderer runs passed 481 tests with all four optional settings
off, then failed one sampler heap-sync test with all four on. That failure did
not reproduce in three focused runs or five further full runs (all-on twice,
all-off, setup-only, summary-only; 481 passed per full run). Preserve the first
failure, not just the passing reruns.

The heap-sync fixture used raw VirtualAlloc/VirtualFree without the runtime's
watcher lifecycle notifications. Tests share the address-indexed watcher and
Windows can reuse an address. The fixture now notifies remapping and freeing
and asserts that its heap is tracked; the sampler-copy assertions remain.
Address reuse is a plausible explanation, not a proven root cause of the first
failure. This is test-only code. Final checks after this correction, build
identity, and loader checks are recorded under `checks/` and `build.json` in the
experiment directory; do not equate the earlier reruns with those final checks.

Final validation after the fixture correction passed on 28 November:

- 481 renderer tests passed in each optional-settings mode, 41 ignored and the
  one pre-existing timeline/PDB test filtered. Both runs include the sampler
  heap-sync assertion that had failed initially.
- Actual RX 7800 XT raw-twin descriptor and completed allocator execution tests
  passed; the allocator execution test also passed on WARP.
- Default and diagnostics Clippy checks passed with warnings denied, and the
  source asset policy passed for 290 tracked files.
- The diagnostic executable built from `1a22de64b0f08eb130a8cb5b30c439f0b0328674`.
  Its SHA-256 is
  `B3D21C859833E56BDC1AD2D75FC7DF0276357C5CE68FE088F661C39AAE714260`.
  Both this executable and the preserved confirmed executable passed the
  five-module loader check with zero missing imports.

The control was launched at 21:26 IST with PID 10108, and Combined at 21:41
with PID 24480. Both startups confirmed a 2560x1440 scene, separate 3840x2160
interface and render scale 1.0. Loading-screen FPS is excluded. Offline passes
do not prove the root cause of the original intermittent test failure.

## Runtime comparison

Use two executable identities: confirmed E1BFA15A and the combined build.
Switching all four flags off in the combined binary does **not** remove its
always-active lookup and upload changes, so it is not a complete control.

Control and Combined use identical resolution, quality, shader translation and
cache settings and separate copies of one save snapshot taken after a normal
game exit. The original confirmed executable and canonical saves were preserved
during testing. A full comparison needs the same position/camera and visible game,
shader warm-up, at least 90 seconds per stationary run, followed by the same
drive/interior/recovery route. Record time of day, draw count, frame times,
private/resident RAM, VRAM, refresh/snapshot timings, errors and visual reports.
Repeat in reversed order if a small difference could be run order or workload.

Do not promote the bundle to main on offline checks alone. Keep an improvement
only if its cost/benefit is demonstrated; split a regression back out with the
existing feature toggles or individual merge ancestry. No fresh fork patches
are enabled in this bundle. The separate fork review is
`docs/fork-survey-20261128.md`.

The prepared seed and each preset initially contain 27 identical save files
(26,176,764 bytes). Because E: has little free space, both presets use the same
verified warm cache clone on D: (4,724 files, 654,321,074 bytes), with temporary
runtime files on D: too. The original E: shader cache is preserved. The capture
records 120 seconds, with the first 30 excluded from stationary comparison;
remaining interval statistics are not individual-frame percentiles. Use
`E:/GTA6-VIctory-Data/experiments/combined-20261128/tools/launch-combined-experiment.ps1`
with `-Preset Control` or `-Preset Combined`, after a normal exit between runs.

## Paired gameplay result

The user confirmed the repeatable street view, then repeated driving and a
Jason's house visit in each build and returned to the original outdoor spot.
Each street capture lasted 120 seconds (first 30 excluded); each house segment
uses 90 seconds from its user marker; each outdoor recovery capture lasted
60 seconds. Control's route recorder ran 360 seconds, Combined's 345 seconds;
the latter was stopped normally by a recorder stop request before starting the
dedicated recovery capture. No game was stopped forcibly.

| Phase | Control FPS estimate | Combined FPS estimate | Control / Combined mean draws |
| --- | ---: | ---: | ---: |
| Street, after warm-up | 11.858 | 11.772 | 9,727 / 9,514 |
| House, full 90 seconds | 11.181 | 11.129 | 8,942 / 9,236 |
| House, last 60 seconds | 11.373 | 11.277 | 9,115 / 9,266 |
| Outside recovery | 11.750 | 11.750 | 8,959 / 9,338 |

FPS estimates are 1000 divided by unweighted means of roughly five-second
renderer interval means. They are not exact frame counts or individual-frame
percentiles. The street result is -0.086 FPS (-0.73%) with 2.18% fewer draws in
Combined: **no meaningful FPS gain or confirmed regression**. House and recovery
results are similarly unchanged. User-confirmed positions do not fix population,
weather/time of day, streaming, run age or run order. The changing-route average
is not used as a matched benchmark. No reversed-order repeat was performed.

All six bounded captures contained zero error matches, zero shader-error
matches and zero counter-error samples. The user reported correct/no new
graphical problems in both builds. This is one short route per build, not a
long-duration stability guarantee.

There is a residency lead, not demonstrated allocation savings:

| Phase | Control private / working set GiB | Combined private / working set GiB |
| --- | ---: | ---: |
| Street | 27.464 / 21.505 | 27.634 / 20.774 |
| House, 90 seconds | 28.886 / 24.025 | 28.943 / 21.492 |
| Outside recovery | 28.957 / 24.057 | 28.891 / 18.131 |

Combined's smaller working set is worth a focused repeat, but commitment remains
about 28.9 GiB in both builds. OS residency decisions, background pressure,
driver mappings and run order can change the working set without reducing
allocations. Recovery system-wide page-read/output counters also differed;
they do not prove game pagefile thrashing or attribute the working-set difference
to this bundle. VRAM mean in recovery was 12.577 versus 12.473 GiB. These
accounting categories overlap and must not be added together.

At the last Combined cleanup line, cumulative counters since startup showed
125 idle lists released and 122 MiB spare scratch freed, alongside 12,003 list
allocator and 11,427 prelude allocator replacements. These are lifecycle events,
not a total-memory or frame-rate improvement. Refresh coalescing and cached setup
counters confirm those paths were exercised. Several all-thread CPU counters
were lower, but preparation interval time and final frame time did not improve.

Evidence is in `stationary-comparison.json`, `result.json`, the six capture
manifests, per-capture summaries/raw intervals and user markers under
`E:/GTA6-VIctory-Data/experiments/combined-20261128`. The first control interior
marker's offset and planned boundary were normalized to their ISO timestamps;
the earlier marker files are retained. No samples were discarded to make the
result look better.

Decision: keep `codex/experiment-combined-20261128` as an optional experiment;
do not merge its six performance changes into main as an FPS improvement. The
successful tree/HUD baseline stays on main. Consider an isolated, reversed-order
memory-residency repeat if that becomes the priority. For FPS, investigate a
larger measured cost such as descriptor-copy batching or large untracked-buffer
snapshots, with their own tests, rather than adding further tiny lookup changes.

## Restoration

At the user's request, the Combined game was closed normally and the confirmed
E1BFA15A executable was relaunched at 21:56 IST with PID 13764, without comparison
flags. Latest test saves (27 files) were verified and carried over. The original
canonical saves remain at
`E:/GTA6-VIctory-Data/experiments/resolution-1440p/data-before-combined-20261128-215645-772`;
the seed, control and combined save copies remain too. `restoration.json` retains
both file inventories and the previous profile/launch manifest.

Only the restored runtime's cache/TEMP paths continue using the existing D:
clone because E: is nearly full; its original profile and E: cache are preserved.
Graphics settings and the confirmed executable are unchanged. Both executables,
the experimental branch, failed first-attempt logs and complete comparison
evidence remain available for rollback or further tests.
