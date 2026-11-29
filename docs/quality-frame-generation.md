# Fullscreen Quality with frame generation

This is a separate experiment on our original Main-derived Quality build. Main,
Confirmed and the working fullscreen Quality executable stay preserved. RT is off.
The goal is smoother presentation; generated frames do not reduce the simulation
or renderer's frame time, and do not establish an improvement in real gameplay FPS.

## Sources and scope

- Base runtime: `c793e15fcac49e71cf6931051e470888f248642d` on
  `codex/quality-1440p-fullscreen-20261129`.
- Implementation: `codex/fg-quality-fullscreen-20261129`.
- FG reference: locally imported metralhas RT tree at
  `1382e9166dda13d8706ee14a69f0632f539e33c4`, initial import
  `734d35f65a363c90b346b25e386c686b4c97e50c`. Its authentic upstream URL and
  revision are unknown. The supplied 254-file manifest hash is
  `86f6209a69cbf513058b1fae909c88c561ca461b893fd5d8ea28167ecb8e9427`.
  The inherited source credits PastiiJay/mintymerry7-create/VIctory-7900XTX
  `9e7082f1`; that abbreviated attribution is unverified.
- Official AMD SDK v2.4.0, exact revision
  `7539ae8b6568ad29ed78a753404351daf3b5cca7`:
  <https://github.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/tree/7539ae8b6568ad29ed78a753404351daf3b5cca7>.
- AMD-signed frame-generation DLL SHA256:
  `e6843252f58b0341a0d80f6a20bc0d840643ee95bc48c22cac08745344577bb6`.
  It stays on E: alongside the existing signed upscaler.

Only the FG module, separate scene/UI composition, presenter hooks and successful
FSR-dispatch inputs were adapted. The foreign RT, allocator and memory stack were
not imported. Review found no process launch, network, credential access or file
mutation in the adapted runtime paths; loading the explicitly configured AMD DLL
is required. This is a scoped review, not a security audit of the entire fork.

## Adaptations for the 7600 / 7800 XT / 32 GB PC

- Keep existing Quality rendering at 1706 x 960, output 2560 x 1440 fullscreen,
  separate 4K HUD, descriptor batching and our section/memory settings.
- Select an adapter-offered analytical `3.1.*` FG provider. Do not select an ML
  provider while the reference lacks world-space camera vectors.
- Copy each frame's depth and motion vectors into eight slots, capped at 256 MiB
  of committed input textures. SDK resources, UI and swapchain allocations are
  additional; this is not a cap on all FG memory.
- Prepare at the host present, after copying the matching title frame's inputs.
  Early preparation was reported unsafe in the reference and is removed here.
- Reuse an input slot only after its old prepare has been submitted/presented on
  the same host queue. This is queue ordering, not proof of GPU completion.
- Refuse size/format changes for occupied slots rather than keeping an unbounded
  retired-texture list. Disable FG for the run on preparation/configuration or
  allocation failure. Keep native scene plus HUD presentation as the fallback.
- Pass local context pointers to the SDK; publish created contexts atomically.
  Configure the frame before preparation and avoid configuring the same enabled
  frame twice. Separate HUD composition keeps interface text out of interpolation.

## Evidence and recovery

Evidence, profile, build helper, launch helper and isolated saves:
`E:/GTA6-VIctory-Data/experiments/quality-fg-1440p-20261129`.
The last Quality game closed normally at 17:10:59 IST. All 28 latest save files
were copied and hash-verified, with an additional backup on D:. Originals remain
in the fullscreen Quality data folder. See `preservation.json` for exact hashes.

The first native context check failed because the new provider query passed a
pointer to a null context. AMD returned code 6 for that form; its global query
requires a null context argument. The corrected form enumerates analytical 3.1.6.
This was a binding failure, not evidence that the GPU lacks FG support.

The final two FG checks pass, including native analytical 3.1.6 context creation
and successful destruction on the 7800 XT. The SDK does not promise to clear the
caller's pointer after destruction; the initial smoke test's extra null-pointer
assertion was corrected. GPU readback passes for combined composition, scene
alone and the separate premultiplied HUD. Clippy, compilation and the game's
import check pass. The copied launcher also needed its FG-off guard changed to
require FG on; the guard caught that before executing the game.

Runtime source: `af22bf8551ec6d17dc1154d538b00d7e0b8e4b10`.
Executable: `D:/GTA6-VIctory-Builds/quality-fg-1440p-af22bf8551ec-20261129-173643/victory.exe`.
SHA256: `99EB263A2ECE78F33AA688E64C58310685981614F6110C4F07F826E3899BE0F0`.
It launched separately at 17:37:25 IST. Gameplay, pacing and memory lifetime
results remain pending. No FPS gain is established yet.

Startup inspection found the local Player(A) / AccountPicker(Y) screen. Two
synthetic Enter presses did not advance it. FG has not received title upscale
inputs there: zero prepare/generation activity and zero copied inputs. The menu's
30 FPS must not be reported as gameplay FPS or an FG result. Leave this copy open
and continue with the local player using the controller before assessing FG.
World-space camera vectors are still unknown/zero; analytical interpolation
quality also remains an explicit gameplay check.

The separate desktop entry is `Play VIctory Quality 1440p FG.cmd`. To rebuild it
after closing the game normally, select its branch and run the preserved helper:

```powershell
git -C D:/GTA6-xbox switch codex/fg-quality-fullscreen-20261129
& E:/GTA6-VIctory-Data/experiments/quality-fg-1440p-20261129/build.ps1
```

The helper compiles the layer, takes an executable snapshot and checks game
imports; the launcher starts that snapshot with the recorded settings, original
game files and isolated saves. The executable does not contain the game's assets.

Keep real rendered-frame counters separate from successful generation callbacks
and SDK-reported presents. Callback success alone is not a physical screen-refresh
measurement. At the current low base FPS, visual artifacts and input latency need
user assessment even when interpolation is active.

To return to the preserved setup after closing the test normally, use
`Play VIctory Main FSR 1440p.cmd` on the desktop. It continues selecting Quality
with FG off. Copy latest test saves only after normal exit, with backups and hash
verification; never overwrite the original save snapshot to switch presets.
