# Bounded CPU buffer-copy census

This diagnostic measures candidate repeated traffic. It never skips a copy,
changes GPU writes, delays CPU publication or removes coherence checks. Base:
fullscreen Quality `c793e15fcac49e71cf6931051e470888f248642d`.
Branch: `codex/diagnostic-copy-census-20261129`. This is original local code;
no external runtime code or new SDK is imported.

The prior scheduling-only fusion test copied about 89 MiB/frame but did not
improve frame time (87.4 versus 87.3 ms). The new question is whether actual
refresh traffic repeats, rather than whether its work can move between phases.

## What is counted

Only normal `Shadow::copy` refreshes into explicitly identified committed
write-back CPU mappings are scoped. The existing fault-safe copy runs first
(default-on `safecopy`; ReadProcessMemory is the explicit fallback).
Successful complete copies contribute virtual source-range overlap and sampled
content fingerprints; failed/partial copies are counted but never inspected.
Mapped VRAM, in-place memory and unknown/test mapping provenance are excluded.
Special word-run upload/merge paths, snapshot baseline copies, textures, GPU
transfers and readback are outside this first family. The layer's general
copy-preparation counter is not an interchangeable denominator.

Range unions within an observed submission/mapping epoch distinguish same-owner
overlap from coverage previously copied only to another owner. The source is a
virtual address, not a canonical physical allocation identity. Logical source
overlap is not proof of duplicated physical backing or unchanged contents.

Stable logical 4 KiB block selection samples about one in sixteen block indices.
Each selected chunk is hashed in full from the initialized destination while
the caller still owns its refresh range. No new title-memory reads are added.
Owner and observed submission IDs classify equal fingerprints as same-owner or
cross-owner, within or across submissions. Contents are not emitted to logs.
Equal hashes are candidate repeated contents, not byte-verified equivalence or
proof the GPU destination has remained current. Aliases, GPU writes, baseline
provenance and resource generations still need an invalidation contract before
any copy can safely be removed.

## Bounds and interpretation

- At most 64 MiB hashed per one-second admission bucket, 8,192 fingerprints,
  4,096 geometry nodes, 256 geometry owners and 8,192 scanned blocks per copy.
  Bucket boundaries are not a rolling-one-second bandwidth guarantee.
- Only bounded numeric metadata and fingerprints are retained; no COM/resource
  references, copied payloads, GPU buffers or new lifetime leases.
- Mapping changes invalidate fingerprints; odd/changing mappings, invalid bounds
  and partial copies are rejected. Metadata/sampling caps and rejected bytes are
  reported. Unsampled or untracked traffic must not be extrapolated.
- Observer time is extra diagnostic CPU work summed across workers. It is not
  an FPS saving or a measurement of the copying cost it observes.
- Across-submission equality alone is especially insufficient for reuse: the GPU
  may have changed the destination even when CPU input contents repeat.

Seven focused tests cover interval unions, disjoint owner-overlap accounting,
owner/submission/remap fingerprint classes, caps, budget admission, pointer bounds
and a real guarded copy with unchanged bytes. Diagnostic application Clippy passes.
Initial compilation caught an interval-frame counter type mismatch and a Rust
Drop-type constructor update; both were fixed before tests. Gameplay results are
pending. No avoidable-byte, memory-saving or FPS improvement is established yet.

Evidence/helpers/isolated saves:
`E:/GTA6-VIctory-Data/experiments/copy-census-20261129`.
The prior game closed normally at 18:33:05 IST. The current Quality executable,
profile and all 28 latest save files were preserved and hash-verified, including
a separate backup on D:. Tools remain on E:, warmed compiler/cache/builds and
TEMP on D:. The usual Quality desktop launcher stays unchanged.

Use one short confirmed balcony scene with Quality fullscreen 1440p, separate
4K HUD and RT/FG off. The diagnostic is enabled by `VICTORY_COPY_CENSUS=1`;
normal play leaves it off. No off/on FPS comparison is needed for this census.
Restore the confirmed Quality executable after normal exit and carry over the
latest isolated saves only with backups and verification.

## First confirmed balcony result

Runtime source: `b3dd75a35da06f28301ad1493dc905c26c96f343`.
Executable SHA256:
`38FF867B118D714B51A616D823A17D1BC9D20D514D83BF34CF9FA3121EC700A3`.
Seven checks, Clippy, non-diagnostic compilation, build and import checks pass.

The primary capture is 18:57:33-18:58:03 IST, 30.064 seconds. Four reported
intervals after excluding the first ten seconds give these per-frame means:

| Observation | MiB/frame |
| --- | ---: |
| Scoped refresh-copy requests | 63.151 |
| Accepted geometry coverage | 47.289 |
| Same-owner overlap within an observed submission | 0.00694 |
| Cross-owner virtual-range overlap within an observed submission | 0.16282 |
| Fully sampled chunks | 3.496 |
| Sampled chunks matching earlier hashes | 1.213 |
| Same-owner matches across submissions | 1.060 |

Equal hashes represent 34.689% of the sampled bytes; the sampler covered 5.537%
of tracked traffic. **This does not mean 35% of overall copying can be removed.**
About 1.717 MiB/frame, 49.1% of the sample, had no prior reference and remains
unknown. Changed sampled chunks total 0.567 MiB/frame. The main observed lead is
temporal repetition in the same owner, rather than large same-submission overlap.

Geometry caps excluded 11.744 MiB/frame; fallback reads accounted for 1.646 and
remap/preparation rejection for 2.473. Hash budget/cache/scan caps and invalid
bounds were zero in this window. Observer time was about 2.96 ms/frame summed
across workers, excluding some scope/early-exit costs; it is intrusive overhead,
not a critical-path saving. The two metrics of overlap and content repetition
overlap each other and must not be added.

The initial 60-second capture is retained separately. Its location was initially
unconfirmed, with the user confirmation recorded at 48.088 seconds. A fresh
30-second confirmed balcony capture supplied the primary result. The user
confirmed correct graphics and later no new graphical problems. No renderer or
shader errors were logged. Neither sample establishes an FPS improvement.

Safely avoidable bytes remain **unproved**, not measured as zero. Equal input
contents do not establish that a GPU destination is still current. The next gate
is to verify the current destination/invalidation rules for a narrow buffer
family before implementing elision. No copy was skipped by this diagnostic.
See `BALCONY-COPY-CENSUS-20261129` in the catalog and `result.json` in the evidence
folder; raw bounds and interval records are preserved in `census-summary.json`.

The diagnostic closed normally at 19:01:09 IST. The preserved fullscreen Quality
build was relaunched at 19:02:20 with census and FG off. All 28 latest isolated
save files were copied back and hash-verified after backing up both folders to
`D:/GTA6-VIctory-Backups/saves/return-from-copy-census-20261129-190219`.

The later [team review](team-copy-architecture-review.md) corrected the historical
kernel-copy wording and ranked same-scope cost attribution before destination
sampling. The original measurements are unchanged. Verify that actual copying
cost is material before treating repeated contents as an optimization target.
