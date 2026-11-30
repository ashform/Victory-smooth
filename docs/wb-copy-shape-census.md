# Ordinary WB copy-shape census: result

The selective-vector instruction path has **0% shape coverage in the supported
ordinary WB buffer-copy route** in this street sample. Keep the original copy
path. No performance A/B or production vector implementation is justified here.

| Measure | Result |
| --- | ---: |
| Complete-report window | 25.952 seconds |
| Ordinary logical copy requests | 444,501 |
| Ordinary request volume | 17.132 GiB |
| Supported WB/plain complete-read volume | 4.753 GiB |
| Supported large mismatched-alignment bytes | 0 |
| Exact benchmark pair plus tested sizes | 0 |
| Other unsupported roles: large-mismatch ceiling | 0.469% of ordinary bytes |

These are repeated logical copy-request bytes during the window, **not extra RAM
allocations**. All supported-WB bytes had matching source/destination alignment
modulo64. The earlier synthetic3.4x-throughput case did not appear in this route.

Excluded roles had86,232,620large-mismatch request bytes. They are not
admitted candidates. Even broadening the role assumptions would cover only
0.469% of observed ordinary-copy bytes. Texture transfers,GPU copies,
specialized dword/landing bodies and other scenes remain outside this scope.

## Method and limits

Source: `codex/wb-copy-shapes-20261130`; implementation commit
`85174e95decc358b1f64477f3d6a808bf9006bc1`. Exact executable source:
`4fb7546cd0d4476d3f46a1b97dac8274b1c91989`.
Executable SHA256: `6B3E083638654E0AFC1540C9F5B7E8B08D4A8EB5CE64C55B5529FEC5F833FBED`.

A 30.44-second capture followed the user's
street readiness and correct-graphics report. Movement was requested; actual
motion was not independently verified. First/last complete cumulative reports
26/31
cover25.952seconds. All six reports were
complete; bin sums matched summary calls/bytes. Boundary time and loading history
were excluded from the delta.

Only `VICTORY_WB_COPY_SHAPES=1` was added to the preserved fullscreen1440p
FSR Quality profile; heavier tiered observers,RT/FG and intrusive timing were off.
Fixed metadata banks add two relaxed atomic operations per observed request.
Addresses are classified without reading payloads, allocating or taking locks.
Copying,dirty marks,GPU uploads and landing stay eager and unchanged.

Constructor provenance rejects synthetic/mapped/placed/window staging. Complete
reads are separated from fallback/diagnostic outcomes. Supported-role/request
bytes are an instruction-selection upper bound,not a reusable source version or
initialized-staging comparison-filter admission. Cache residency,physical DRAM
traffic and production speed remain unmeasured.

Three focused tests, test-path Clippy `-D warnings`, non-diagnostic compile,
independent review and loader import check passed. No gameplay FPS improvement
or allocation saving is claimed.

## Decision and recovery

Park selective-vector copying for the observed ordinary-WB route:zero shape coverage. Do not repeat an FPS A/B without changed traffic/mechanism. Return to the higher-cost refresh/watch synchronization/publication lead using the existing bounded proposal; cached source-read reuse remains unproved.

Normal Quality executable/preset remain preserved. The latest isolated runtime
data were returned with both pre-return and experiment-latest backups and hash
verification; old destination files were retained. The game was left closed at
the user's request.

Recovery source: `codex/wb-store-probe-20261130` at
`9885f5c4efe3905d2a3db12130b800b4e671a2ac`.
Normal launcher:
`E:/GTA6-VIctory-Data/launchers/Play-Main-FSR-1440p.ps1`.

Evidence: `E:/GTA6-VIctory-Data/experiments/wb-copy-shapes-20261130/result.json`.
Raw sample/evaluation: `E:/GTA6-VIctory-Data/experiments/wb-copy-shapes-20261130/runtime/diagnostics/20261130-090823`.
Save restoration: `E:/GTA6-VIctory-Data/experiments/wb-copy-shapes-20261130/quality-restoration.json`.
Tools/evidence remain onE; warmed compiler/build snapshots,TEMP and save backups onD.
