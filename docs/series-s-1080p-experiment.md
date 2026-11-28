# Series S / 1080p preset comparison

The user requested a quick FPS test of Series S after discussing the lighter
profile. This is a preset change using the existing merged executable; no
runtime code or shader translator was rebuilt or imported.

- Executable: `E:/GTA6-VIctory-Data/build/descriptor-batch/diag/victory.exe`
- SHA-256: `9CCEED71D11C89064069658E3916B6DEEBCE40C94840D0B6B3EE70F40CCA8029`
- Implementation: `9ff015f77dbe2be07443794e23a4cf6fbd9c3330`, merged in
  `e659d7aec69be1dd05f4aeee558de7475b8060de`.
- Console selection: `series-s`; output: `1920x1080`.
- Existing tree/raw-view repair, separate interface plane, descriptor batching,
  2 MiB physical sections and original 4 MiB buffer windows remain enabled.
- `VICTORY_RENDER_SCALE=1.0` is retained for the title's own upscaler. Series S
  may choose its FidelityFX path with a different internal scale; output size
  alone does not establish internal resolution. No FFX scale/upscaler forcing,
  comparison cycling or frame-generation preset is enabled.

This deliberately changes both console profile and output resolution from the
usual Series X / native 1440p setup. Any difference measures the practical
combined preset, not the isolated effect of Series S. Existing X samples are
historical references; time of day, traffic, camera, warm-up and draw counts
can differ. No specific FPS increase is promised. The inherited `findings.md`
also lists an earlier Series S test as unhelpful on that author's machine.

The current Series X profile and canonical saves were preserved. A seed and
working copy of 27 save files are under
`D:/GTA6-VIctory-Data/experiments/series-s-1080p-20261128`; only the working
copy's fullscreen settings were set to 1920x1080. Cache and runtime TEMP use
D: while E: is nearly full. Evidence/tools/logs remain at
`E:/GTA6-VIctory-Data/experiments/series-s-1080p-20261128`.

The import-only check passed all five modules with zero missing imports. The
game launched at 23:07 IST on 28 November with PID 16512. A user-confirmed
repeatable street view is requested for a 90-second sample of frame intervals,
draw counts, CPU, RAM, VRAM and errors, with a visual report covering characters,
textures and HUD size. Shader warm-up or loading frames must be distinguished
from the sample. A single changing-scene run does not prove a general FPS gain.

## Outcome: aborted for visual quality

The user requested aborting this preset because it looked bad. No requested
90-second stationary capture was started or completed, so no FPS gain/loss is
established. Transient window-title readings during travel/loading are not a
benchmark. This rejects the Series S / 1080p preset, not the shared executable's
Series X configuration. The specific visual mechanism was not diagnosed.

The test process was already closed. At 23:10 IST the unchanged confirmed
Series X / 1440p E1BFA15A executable was relaunched with PID 19384. The original
canonical saves/settings were kept; no Series S test-save settings were carried
over. A verified pre-launch save backup is at
`D:/GTA6-VIctory-Backups/saves/20261128-231024-687-Confirmed/data`. The isolated
Series S seed/test copies remain available, and `restoration.json` records the
exact executable, hash, profile and backup.

Main/Confirmed desktop launchers retain the recorded Series X / 1440p profile.
The desktop guide and experiment ledger record this preset as rejected for
visual quality, with no FPS result. No further Series S testing is scheduled.
