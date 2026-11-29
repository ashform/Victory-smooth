# Graphics features on our original base

The user chose the original Main as the development base on 29 November 2026.
They report consistent 10+ FPS there, including the city, and poorer city
consistency in the foreign build even before enabling RT/FSR. This is a user
report, not a newly matched benchmark. Earlier positive metralhas street/brief
drive reports remain in the ledger; they do not establish city consistency.

Main's preserved executable is source `9ff015f77dbe2be07443794e23a4cf6fbd9c3330`,
SHA-256 `9CCEED71D11C89064069658E3916B6DEEBCE40C94840D0B6B3EE70F40CCA8029`.
Source recovery: `codex/backup-main-before-graphics-features-20261129`,
commit `819fdf297df37992a2c5318be6c1bf2974772e4f`. Main's default 1440p preset,
executable and canonical saves are preserved. Confirmed remains the fallback
with the broadest repeated route/shop coverage. The foreign no-RT experiment
and its recovery branch remain available as references.

| Feature | What the source review establishes | Next work |
| --- | --- | --- |
| FSR | Main already has the same `fsr_4k.rs`; the compared HLE upscaler differs only by 26 FG-hook lines. Existing local port history is `cd8dfc06ace7ccb91a19431e74bc2d0de2a10145`, followed by provider fallback `2a8eed9bcc44908e4c2450d07a1e8c5763148c4f`. | Use the existing path first. A separate native-1440p output profile is needed to reduce scene pixels at FSR Quality. |
| Frame generation | The supplied tree has a 778-line `framegen.rs`, plus presentation/swap-chain/UI hooks in GPU host code, module registration and an upscaler hook in HLE. The module has no direct DXR/allocator dependency. | Port this feature separately with an off-by-default switch. Review callback lifetimes, resource states, queue synchronization, UI sizing and failure fallback before enabling. No FG runtime test or gain is established on this PC. |
| Native RT | The separate tree couples AS construction, RayQuery lifting and GPU binding/submission. Longer play retained AS capacity from 640 to 2624 MiB in 637 seconds. | Keep the reference branch. Fix lifetime-aware AS reclamation/budget handling before bringing this path into Main; do not import its memory stack wholesale. |

The supplied external tree has no authentic upstream Git revision. Its exact RT
snapshot is pinned by source manifest SHA-256
`86f6209a69cbf513058b1fae909c88c561ca461b893fd5d8ea28167ecb8e9427`,
local import `734d35f65a363c90b346b25e386c686b4c97e50c`, and section-port runtime
`1382e9166dda13d8706ee14a69f0632f539e33c4`. These identify supplied bytes, not
an authenticated upstream commit. See the review JSON for component hashes.
This was a targeted feature/dependency review, not a complete security audit.

FSR-only preparation used the existing Main executable, without a rebuild or
runtime source change. The check exited 0, bound four modules with zero missing
imports and selected AMD FSR 4.1.2. It did not execute game code, create a title
upscaler context, validate visuals or measure FPS. RT and FG are explicitly off.
Twenty-eight latest closed-session files were copied and hash-verified into an
isolated test directory; Main's canonical saves were not overwritten.

The existing FSR Quality path renders 2560x1440 and outputs 3840x2160. It keeps
the stock 4K frontend, raw-view/tree repairs, UI plane, section cap and Main's
memory/recording settings. This does not reduce 3D pixels versus normal native
1440p Main. It is a feature-readiness preset, not an FPS-boost claim. A future
1440p-output Quality profile must consistently update title render/output sizes,
upscaler context/dispatch resources and the UI/presentation path; changing one
resolution environment variable is insufficient.

Evidence and preserved profiles:
`E:/GTA6-VIctory-Data/experiments/main-fsr-quality-20261129`.
The ordinary desktop Main launcher continues selecting native 1440p. The
separate optional FSR preset can be launched after closing any running game:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "E:/GTA6-VIctory-Data/launchers/Play-Main-FSR.ps1"
```

For this Ryzen 5 7600 / RX 7800 XT 16 GiB / 32 GiB machine, preserve measured
base-frame consistency as the priority. Keep new features independent and
opt-in; report generated/displayed FPS separately from real title frames.
Reusing bounded SDK effects does not establish bounded total VRAM use.

The [1440p FSR experiment](fsr-1440p-experiment.md) is now implemented on its own
branch. Offline GPU/image/display checks and the optimized build/import check
passed; the title created the intended 1706x960 to 2560x1440 context. Gameplay
visuals and FPS remain pending. Its separate desktop command is
`Play VIctory Main FSR 1440p.cmd`; Main's ordinary default remains native 1440p.
