# CPU WB store-filter native gate

Date: 2026-11-30T08:50:55.695457+05:30. Source: `codex/wb-store-probe-20261130` at `98952d3d02770de9dc6be94a5704dee4ca39e93e`.
Recovery: `codex/tiered-memory-manager-20261129` at `6b51aa65888a2ab0b6990a52d3abb071ab3f7235`.
Original local code; no external code imported.

The blanket store filter failed its native gate. Keep it test-only. It reads every
source byte, adds staging reads/comparisons, and skips only identical CPU stores.
Matching-alignment mixed workloads became slower. Five correctness tests passed.

|64 KiB case, nominal35% equal|REP ns/byte|Filter ns/byte|Plain vector ns/byte|
|---|---:|---:|---:|
|warm,src/dst mod64=0/0|0.012534|0.023021|0.012668|
|streaming,src/dst mod64=3/3|0.060161|0.096021|0.062194|
|streaming,src/dst mod64=3/5|0.207076|0.107685|0.060521|

The mismatched streaming example gives about 3.4 times REP throughput with plain
vector copying. The all-different controls also win, so this is an instruction/
alignment lead, not proof that skipping identical stores helps. Congruent
streaming and warm results prevent a blanket vector replacement. **No FPS gain
or memory-allocation saving is established.**

## Method and limits

The first surprising result prompted a plain always-store AVX2 control. Review
caught that `Vec<u8>` does not guarantee cache-line alignment. Final 36 cases align
all bases explicitly to 64 bytes, assert/log both sources' and destination's low
bits, and rotate path order across 3 rounds of at least 40 ms. Sources alternate every
pass to preserve mixed equality. Actual invariant-block fractions are logged.
Warm single-piece and 64 MiB-per-buffer sets are synthetic extremes. Small timing
differences remain inconclusive.

Earlier raw results and exact source snapshots remain on E: with their address
classification limitation. Use the explicit-alignment controls for attribution.
The primitive benchmark omits production admission, mapping synchronization and
counter overhead; positive cases alone cannot establish complete-helper speed.

## Correctness and source audit

The native leaves use volatile Win64 registers, `vzeroupper`, bounded 32-byte
operations and exact tails. Registered test-only fault exits cover source/staging
accesses. Faults return no skipped-store credit. A test repeats the full original
request through existing fallback and checks zero-filled holes. Other tests cover
unaligned lengths, red zones, inaccessible ends and read-only destinations.

The game never calls the probes; all dirty/upload/landing behavior stays eager.
The source-read/staging certificate needed for cached read reuse remains unproved.

For ordinary copies, `dst-src=data-start` is constant per Shadow. View offsets
cannot create mismatches from congruent bases. Common committed/placed allocation
paths request64 KiB alignment and likely retain congruence. Caller-address creation
is an exception. Existing exported census results contain no usable alignment-byte
counts. See `source-audit.json` for exact code locations.

## Next gate

Reject blanket WB store filtering. Count actual mismatched-modulo64 bytes and request sizes in ordinary WB refreshes using bounded existing observation hooks. Common allocation paths are likely congruent; prevalence is unmeasured. Only material mismatched traffic justifies a default-off selective vector path and one short relevant game check. Cached source-read reuse still needs a complete source/staging certificate; retain every GPU upload and eager fallback.

Measure byte/request-size coverage rather than owner counts. Do not convert these
CPU throughput numbers into promised frame-time savings.

## Validation, recovery and reproduction

Five focused native correctness tests passed; two measurements are ignored by
default. 36 final controlled cases completed. Test-path Clippy with `-D warnings`,
non-diagnostic compilation and whitespace checks passed.

Normal Quality SHA256: `9060373B3E6C247744D566B511749D70EAEE3F5B79380C7EECBE863676A6BAE0`.
24 save-folder files matched their pre-experiment hashes. Game remains closed.
Normal launcher: `E:/GTA6-VIctory-Data/launchers/Play-Main-FSR-1440p.ps1`.
Evidence: `E:/GTA6-VIctory-Data/experiments/wb-store-probe-20261130/result.json`.
24 files currently under save folders were hash-verified. The earlier28-file restoration count included auxiliary runtime data; restoration also retained older destination saves. Historical manifests are preserved.
Tools/evidence stay on E:; warmed compiler output and TEMP stay on D:.

Load the existing experiment environment, then run:
`cargo test --profile diag --lib --offline --locked -p victory-gpu --features diagnostics wb_store_probe -- --test-threads=1`

For the controlled measurement:
`cargo test --profile diag --lib --offline --locked -p victory-gpu --features diagnostics wb_store_probe::vector_and_alignment_control_benchmark -- --ignored --nocapture --test-threads=1`
