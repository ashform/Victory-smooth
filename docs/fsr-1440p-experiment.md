# FSR Quality with 1440p output

Branch `codex/fsr-1440p-quality-20261129` starts from Main
`0b933cb8f087e149bc6498806a1ea63a66419b52`. Main's known executable, default
native-1440p profile and canonical saves remain preserved. Evidence and isolated
save copies are in `E:/GTA6-VIctory-Data/experiments/fsr-1440p-quality-20261129`.

This extends our existing Main FSR integration. It does not import the foreign
runtime, allocator, RT path or frame-generation module. Existing provenance is
in `docs/graphics-feature-port-plan.md`: local FSR port
`cd8dfc06ace7ccb91a19431e74bc2d0de2a10145`, fallback fix
`2a8eed9bcc44908e4c2450d07a1e8c5763148c4f`, and the supplied metralhas reference
manifest/checkpoint. This implementation reuses our already-tested separate-UI
display patch and Main's memory/recording switches on the Ryzen 5 7600,
RX 7800 XT 16 GiB and 32 GiB RAM.

The new explicit `VICTORY_FSR_OUTPUT=2560x1440` profile selects Quality through
the legacy `VICTORY_FSR_4K=quality` switch. It requires Main's plane compositor
and `VICTORY_UI_PLANE=1`. The expected scene is 1706x960, FSR output 2560x1440
and separate interface 3840x2160, composed to the displayed output as in Main.
Other 1440p presets are rejected until separately validated. Existing 4K FSR
presets keep their output and cache path when the new setting is absent.

Before mapping, the image patch checks the title hash and all dependent FSR
instructions. The loader validates every display-mode/patch range before
writing the 1440p scene, 4K interface and 94 MiB display pool to the prepared
copy. It preserves both original display calls and the height-change path.
FSR resources/context sizes remain driven by the title's own settings; the HLE
still validates dispatch dimensions against resources and context bounds.
The 1440p profile has its own image-cache directory. No game file is changed.

Checks include the old 4K presets, explicit profile/cache selection, correct
1440p scene/4K HUD and pool instructions, and rejection of changed FSR or
display bytes without a partial patch. The existing GPU test now supports a
1440p target and checks the real SDK's sizes, positive jitter-phase count,
two temporal dispatches, output readback, device status and context destruction.
These are correctness checks, not gameplay performance tests.

Twenty-eight latest save files were copied and hash-verified for the isolated
test. E: holds tools, profile/evidence and helpers; the warmed D: compiler cache,
build snapshots, save backups and TEMP are reused. Main's warmed shader cache
is reused because GPU/shader runtime code is unchanged; prepared-image caches
are distinct. RT and frame generation remain off.

The scene has about 56% fewer pixels than native 2560x1440, which is not a
measured frame-time saving. FSR adds work, and CPU recording/readback can still
limit FPS. Build/provider checks, actual gameplay dispatch sizes, HUD/visual
correctness and a short play sample must be distinguished in the result.
No FPS gain, reduced total memory usage or long-term stability is established
until captured. Main is not merged or replaced by this experiment.

The optimized build is pinned to `6fc99a5d68eacadfbcf823fe3be29e157c240179`:
`D:/GTA6-VIctory-Builds/fsr-1440p-6fc99a5d68ea-20261129-154937/victory.exe`,
SHA-256 `12F480FC5615EDED14DF2EF71E553867790BCD20925C7AB0FF3050B1803E2300`.
All 16 offline tests passed, plus Clippy with `-D warnings -A dead_code`.
The loader check exited zero with no missing imports in four loaded modules.
The launched game selected FSR 4.1.2 and created a context with 1706x960 render
and 2560x1440 output. At recording time the visible counter was a 30 FPS,
11-draw menu/loading view; it is excluded from gameplay/performance evidence.
Actual title temporal dispatch, gameplay HUD and visual validation remain
pending. The GPU fixture's successful two-frame dispatch/readback is separate
from this pending gameplay check.

Use the separate desktop command `Play VIctory Main FSR 1440p.cmd`, or:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "E:/GTA6-VIctory-Data/launchers/Play-Main-FSR-1440p.ps1"
```

The launcher verifies the executable/provider identities and makes a verified
save backup before execution. Close any game normally before launching again.
To build this feature branch yourself, close the game, select the branch and
run its preserved build helper:

```powershell
git -C D:/GTA6-xbox switch codex/fsr-1440p-quality-20261129
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "E:/GTA6-VIctory-Data/experiments/fsr-1440p-quality-20261129/build.ps1"
```

The subsequent [Performance experiment](fsr-1440p-performance.md) adds a
separate 1280x720-to-1440p preset. This Quality executable and its saves/preset
remain preserved; the newer source supports both modes independently.

The user subsequently selected [Quality in fullscreen](quality-1440p-fullscreen.md).
The desktop Quality-1440p helper now selects that preset. The original windowed
Quality executable/profile and its direct experiment `launch.ps1` are preserved.
