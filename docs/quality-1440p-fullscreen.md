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
