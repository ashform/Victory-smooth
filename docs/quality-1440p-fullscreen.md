# FSR Quality and fullscreen 1440p

The user selected Quality with fullscreen 2560x1440 on 29 November. The primary
display was already 2560x1440; no Windows display mode or DPI setting changed.
The build adds opt-in `VICTORY_BORDERLESS=1` to the title's window-creation
wrappers. Large top-level captioned title windows use popup style and the primary
screen bounds before creation on their own UI thread. Children/small helpers
and the normal path retain their prior fitting behavior. There are no changes
to GPU recording, shader translation, memory policy or FSR dispatch code.

Branch: `codex/quality-1440p-fullscreen-20261129`.
Runtime: `c793e15fcac49e71cf6931051e470888f248642d`.
Executable:
`D:/GTA6-VIctory-Builds/quality-1440p-fullscreen-c793e15fcac4-20261129-165412/victory.exe`.
SHA-256: `9060373B3E6C247744D566B511749D70EAEE3F5B79380C7EECBE863676A6BAE0`.
Evidence: `E:/GTA6-VIctory-Data/experiments/quality-1440p-fullscreen-20261129`.

FSR Quality renders 1706x960 to 2560x1440 with the existing separate 4K HUD.
The launched title selected FSR 4.1.2 and created that context. Its fullscreen
log reports 2560x1440. A read-only Computer Use window capture confirmed bounds
2560x1440 at (0,0), without the game title bar. An AMD overlay was visible at
the left and was left untouched. This verifies startup window presentation,
not in-game HUD/shader correctness or a measured FPS gain.

Clippy and the optimized build/import check passed; the four loaded modules
had no missing imports. Prior Quality/Performance image/SDK tests are reused,
not claimed as newly rerun for this window-only change. RT and FG remain off.
The prior Performance game had closed normally. Twenty-eight latest files
were copied and hash-verified into isolated saves, with another verified
pre-launch backup. Main, windowed Quality and Performance originals remain.

The preferred Quality desktop launcher is `Play VIctory Main FSR 1440p.cmd`.
Its preserved E: helper now delegates to the fullscreen preset. The prior
windowed helper is backed up under this experiment, and its original direct
launch remains available at
`E:/GTA6-VIctory-Data/experiments/fsr-1440p-quality-20261129/launch.ps1`.
The explicit fullscreen helper is:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "E:/GTA6-VIctory-Data/launchers/Play-Main-FSR-1440p-Fullscreen.ps1"
```

Close any game normally before switching. To rebuild, select the fullscreen
branch and run its experiment `build.ps1`. Tools/evidence remain on E:; the
warmed compiler cache, build snapshots, TEMP and save backups remain on D:.

The subsequent 30.07-second free-play street sample (17:04:11-17:04:41 IST)
contains six renderer/process intervals. The user confirmed street and correct
graphics; exact position/camera/route and response timing are unconfirmed.
Reported FPS averaged 11.8 (median 12.4, range 9.8-12.6); mean interval frame
time was 85.483 ms at 6695-10543 draws. No renderer/shader errors or pipelines
being compiled were logged in the sample. Private commitment averaged
27.97 GiB; GPU dedicated/shared counters averaged 11.66/7.44 GiB. There is no
paired native-resolution control or proved FPS/memory saving.

Preparation averaged 55.05 ms, including reported copy preparation of
21.82 ms; relay copy-back averaged 17.85 ms. These overlapping timings are not
added or treated as recoverable savings. The next real-FPS candidate is the
deferred [snapshot-fusion experiment](snapshot-fusion-experiment.md): its prior
byte/activity gate passed, but synthetic scheduling showed no gain and normal
gameplay speed remains unmeasured. Resume that comparison on this base before
claiming any benefit. FG remains a separate feature for displayed frames.

Evidence: `street-result-20261129-170411.json` and catalog sample
`STREET-QUALITY-FULLSCREEN-20261129`; original startup evidence is retained.
