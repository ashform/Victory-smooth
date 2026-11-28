# Graphics and performance fork review, 28 November 2026

Stable base: `72acd508`. Candidate branch: `codex/graphics-listed-views`.
Only the command-list raw-view repair is implemented here, opt-in with
`VICTORY_LIST_RAW_TWINS=1`. Main, its binary and original saves are preserved.
The user reports better trees in the first test. The old gun-shop artifacts
remain, and no FPS gain is established. Repository reports alone do not
establish the best renderer on the RX 7800 XT / Ryzen 5 7600.

## Source snapshots

| Repository | Reviewed source |
| --- | --- |
| [KLBF Lab](https://github.com/PastiiJay/klbf-lab) | Main `1142d3ef`, stable-amd `6f53d9ad`, beta-2 `54a9d355`, and selected changes on v26.11.5 `77b359ed` |
| [RAZDA4A XEN](https://github.com/crossducking/RAZDA4A-XEN) | Main distribution `fd806e1e`; Rust source on dev `46723850`; selected Wave 11 change `75333d7b`; PR #6 metadata and file diffs at `31a3ea9c` |

The inventory contains 78 KLBF pull requests and seven XEN pull requests,
including closed entries. This is a triage of both inventories plus review
of selected code, not a full audit or benchmark of either entire fork.
Full SHAs, fetched metadata, selected patches and check logs are stored in
`E:/GTA6-VIctory-Data/reviews/visual-forks-20261128`.

KLBF's stable release uses `stable-amd`, not the default main code. Its
published 30.2 displayed FPS includes frame generation, with 16.0 base FPS
on a 9070 XT / 9800X3D and an upscaled image. XEN's published baseline uses
a different CPU/GPU, Series S and RT off. These figures do not measure a
gain over our native 1080p Series X configuration.

## Candidates and decisions

| Change | Assessment for this base |
| --- | --- |
| [XEN `75333d7b`: private list-heap raw twins](https://github.com/crossducking/RAZDA4A-XEN/commit/75333d7bb30ac5e0920a1e5c7fe4f60aa7d7a45f) | Implemented narrowly, with stricter construction scope and slot checks. Directly matches null-view evidence. |
| Same XEN commit: adjacent packed textures and failed-upload retries | Separate visual candidates. Do not bundle their aliasing, queue and lifetime changes into this test. |
| [KLBF `0873f22`: larger indirect foliage budget](https://github.com/PastiiJay/klbf-lab/commit/0873f2261fe32582aec712c3c748341929a331e2) | Conditional fix. Our inspected run rejected zero indirect records for budget exhaustion, so there is no present evidence for increasing its hang guard. |
| KLBF `64ff6a0`: foliage lighting passes | Changes KLBF's name-based pipeline exclusion policy. Our pipeline compiler has no equivalent exclusion gate; copying its policy is not an established fix for our glitches. |
| [KLBF `bc0f83a`: adjacent refresh coalescing](https://github.com/PastiiJay/klbf-lab/commit/bc0f83afbfa5cf99e849a7ce6dfbf277580d0704) | Promising separate CPU candidate: only adjacent refresh steps of the same copy combine. A port needs checked arithmetic, ordering tests and measurements on our deferred-refresh implementation. Not imported. |
| [KLBF PR #42: SIMD texture detiling](https://github.com/PastiiJay/klbf-lab/pull/42) | Performance shortlist. Thousands of changed lines and format/aliasing assumptions need parity tests against our layouts; synthetic throughput is not an FPS result. Not imported. |
| KLBF PR #16: striped descriptor locks | Targets an older global-lock design. Our base already has striped locks and atomic fast checks. Do not replace its newer descriptor protocol wholesale. |
| KLBF PR #23: release unchanged textures' staging buffers | Potentially modest memory benefit here: the captured run kept roughly tens of MiB of staging, not the whole ~29 GiB process allocation. Not imported. |
| [KLBF `c842d3d`: convolution audio passthrough](https://github.com/PastiiJay/klbf-lab/commit/c842d3d1b9ed184b2172e5fbf48f446dd3aff27a) | Matches the earlier silent-phone report. An audio approximation rather than convolution emulation; keep it a separate audio test. Not imported. |
| [XEN PR #6: Wave 12–13 integration](https://github.com/crossducking/RAZDA4A-XEN/pull/6) | Its author explicitly reports no in-game run. Preset changes do not establish a measured fix for low FPS or dark interiors. Not imported. |

## Why the raw-view repair is first

The preserved stable run's 79 active raw-view log intervals averaged
426 null raw twins per frame, with a maximum interval average of 828.
The last active interval reported 584.7 unaligned twins and 578.3 null.
All 119 indirect-budget log intervals reported zero rejections. Pipeline
waits averaged 0.008 ms across 24 logged intervals, maximum 0.2 ms.
These are runtime interval counters, not individual frame-time percentiles
or a fixed-view FPS benchmark.

`make_listed` builds descriptors in a thread's CPU-only `ListViews` heap.
Its SRV/UAV raw twins used a repair guard that recognized only the separate
shared staging slot. An otherwise repairable unaligned list twin therefore
became null. XEN recognizes the list heap too.

This adaptation authorizes list-heap slots only during their construction,
while the heap is owned and alive. It checks descriptor-step alignment and
the slot count without overflowing an end address. A scoped guard restores
the previous authorization on normal return and unwind. It does not borrow
the list cache recursively. The existing descriptor address/size validation
and null fallback remain; unsupported descriptor layouts are not edited.

This is primarily a correctness candidate. Rendering previously missing
work can increase GPU work, so an FPS gain is not promised. No shader or
pipeline-cache input changes; the existing warm cache remains usable.

## Offline validation

- 462 renderer tests passed, 36 ignored. The existing timeline symbol-name
  test requiring debug information was excluded, as in prior compact builds.
- Native cached SRV and UAV descriptor regressions passed on the RX 7800 XT
  (`0x1002:0x747e`) with the switch off and on. Off reproduces the null twins;
  on preserves the requested address and size, including cache reuse.
- Microsoft's WARP (`0x1414:0x008c`) passed the unsupported-layout fallback
  check. Bounds, thread isolation, nested scopes and unwind checks passed.
- Workspace Clippy passed with warnings denied, default and diagnostics.
- The diagnostics build and asset policy passed (277 checked files). Import
  mapping bound all five title modules with zero missing imports.
- Full-file rustfmt already reports differences on unchanged main; the port
  follows the surrounding compact style and does not reformat unrelated code.

## Initial game check

The candidate at source commit `d831cd85` ran with the same stable Series X
native-1080p settings, with only the repair enabled and copied save data.
It reused the warm shader cache. Its SHA-256 is
`36A3CF354753868AF408DA721BCE48E9CE954AE3A7C03F87FBBA30C522383C6C`.

The user reported "At the trees; looks better", then the same older shader
glitches inside the gun shop. Each following sample lasted about one minute,
with stationarity and visibility requested. These are sampled title counters:

| View | Mean title FPS | Mean title frame time | Mean draws/frame | Forced-null raw twins/frame |
| --- | ---: | ---: | ---: | ---: |
| Trees | 11.08 | 89.15 ms | 10,851 | 0 |
| Gun shop | 16.17 | 62.53 ms | 3,853 | 0 |

The log excerpts averaged 1,165 unaligned raw twins/frame at the trees and
420 in the gun shop, with none forced null. Neither excerpt matched a fatal
or device-loss error. A normal window screenshot taken after the shop's
timing sample showed large dark polygon shapes and bright, noisy reflective
surfaces. No GPU command-stream frame capture or replay was performed.

This confirms the repair is exercised on the AMD device and accompanies a
user-reported tree improvement. It does not solve the remaining interior
artifacts. There is no matched switch-off sample, so neither an FPS gain nor
a regression is established. The shop and tree FPS must not be compared as
an improvement: their scenes and draw workloads differ.

The candidate remains on the experimental branch, with the switch off by
default in code and on in the isolated test preset. Main and the preserved
stable executable are unchanged. Test saves, launch manifests, user reports
and measurements remain under `E:/GTA6-VIctory-Data/experiments/listed-views`.

## Imported code scope

The imported runtime portion adds no dependency, network operation,
downloader, process invocation, bundled binary, allocator policy or shader
translation change. This statement is scoped to the selected code; no
claim is made that downloaded release binaries have been audited.
