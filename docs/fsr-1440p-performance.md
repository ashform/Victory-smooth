# FSR Performance at 1440p

The user requested Performance after the separate Quality trial. Branch
`codex/fsr-1440p-performance-20261129` extends the Quality implementation;
Main's native-1440p runtime and the Quality executable/profile are preserved.
Evidence: `E:/GTA6-VIctory-Data/experiments/fsr-1440p-performance-20261129`.

The scene renders at 1280x720, FSR outputs 2560x1440, and our separate 4K HUD
plane retains its existing composition/layout. This is 75% fewer scene pixels
than native 1440p, not a measured frame-time saving. FSR has its own GPU cost,
CPU work is unchanged and image quality will be softer. RT and FG stay off.

This changes the existing FSR preset only. Performance uses SDK mode 3 and the
already implemented, byte-checked private scale literal at 0.5. It has a separate
prepared-image cache from Quality. Balanced at 1440p remains rejected until
validated. No foreign GPU/allocator/RT runtime is imported. The prior Quality
image/display and FSR integration provenance are retained in
`docs/fsr-1440p-experiment.md` and `docs/graphics-feature-port-plan.md`.

Four profile/image tests cover both supported 1440p modes, unchanged 4K modes,
HUD/pool instructions, the actual scale-load target and no partial patch on
changed bytes. The real SDK GPU fixture passed two Performance dispatches,
resolution/jitter queries, output-colour readback, device status and context
destruction using FSR 4.1.2. Clippy passed with `-D warnings -A dead_code`.
The unchanged loader display code's 11 checks from the Quality build are reused,
not claimed as rerun. These checks do not establish gameplay visuals or FPS.

The Quality run was already closed normally. Twenty-eight latest save files
were copied and hash-verified into a separate Performance folder. Main and
Quality saves remain untouched. Main's warmed shader cache, D: compiler cache,
snapshots/TEMP and E: tools/evidence are reused. No new tools were installed.

The separate launcher makes a verified pre-launch save backup:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "E:/GTA6-VIctory-Data/launchers/Play-Main-FSR-1440p-Performance.ps1"
```

The launch/build result and exact runtime/executable hashes are in this
experiment's `build.json` and `result.json`. Until actual title dispatch and a
familiar-scene check, neither visual correctness nor an FPS gain is established.
Main's ordinary desktop launcher retains its native-1440p settings. The Quality
launcher and executable remain available independently.

Runtime checkpoint: `8d56c8a61307acb7747ad8bfcc4b0893c3a532fc`.
Executable:
`D:/GTA6-VIctory-Builds/fsr-1440p-performance-8d56c8a61307-20261129-162033/victory.exe`,
SHA-256 `9A39F1CEDA0AF3438929679130A999D6A8CC40704735532056FD6366ACEC1D6B`.
Build/import passed with no missing imports in four loaded modules. Performance
was launched with its own saves and another verified pre-launch backup. Actual
title context/dispatch proof is recorded separately in `result.json`; a familiar
scene visual/performance report is pending.
