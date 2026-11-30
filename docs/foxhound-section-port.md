# Foxhound remapping consistency experiment

The user requested our FPS-dip fix after confirming that Foxhound lacked it.
This is an isolated port of the accepted physical-section policy at
`69543cd16e92b23feb9f854b684a90c0c3f2dee9`, originally based on fxceless
PR #1274. It starts from our visually checked Foxhound graphics revision
`9fedc3feb6b9c0d84d2721f4a49f77dd0e090c27`, over upstream
`7281175102a5c5347380e3fb550962dfe6b73986`.

Source branch: `codex/foxhound-sections-20261130` in
`E:/GTA6-VIctory-Repos/foxhound-20261130`.
Evidence and pinned build identity:
`E:/GTA6-VIctory-Data/experiments/foxhound-sections-20261130`.

The preset caps eligible physical allocations of at least 1 GiB at **2 MiB
per backing section**. This is a mapping policy, not a 2 MiB memory limit.
It aims to reduce the cost of remapping pages belonging to a very large
Windows section. The renderer's smaller constants allocation and known
graphics reservations stay whole. Physical page numbers, contents, mapped
aliases and their lifetimes are preserved. All backing sections must be
created successfully before page numbers are published.

Only this policy and its required section-registry support change. Thousands
of small sections require keyed lookup and removal of retired metadata, rather
than the original linear registry with stale closed handles. DirectStorage's
existing cross-section write fallback is retained and tested with compressed
data spanning a section boundary. Its runtime decoder is not replaced.

Unlike the earlier metralhas port, this Foxhound allocator has no Windows
`POOL_COMMIT` mode to preserve. It already reserves physical sections on
Windows and commits them under Wine; the port keeps that rule per section.
Do not import the other fork's different commitment policy merely to match
the shape of its helper. GPU heap eligibility keeps its existing rules.

For this Ryzen 5 7600, RX 7800 XT and 32 GiB machine, the two launcher settings
are `VICTORY_SECTION_MB=2` and `VICTORY_SECTION_MIN_MB=1024`, matching our normal
Quality preset. Native 1440p, the separate 4K UI, scoped foliage repair, worker
settings and readbacks remain as in the preserved graphics build. RT, DLSS,
FSR and frame generation remain off. The source policy stays off by default.

The targeted checks exercise section registry replacement/cleanup, constants
preservation, writes and aliases across section boundaries, and compressed
DirectStorage output. A short native benchmark compares cap 0 and cap 2 in
alternating order on a 512 MiB allocation with bounded 128 MiB background
pressure. Native remapping microseconds are not gameplay FPS or proof of
the game's critical path. Gameplay checks use one short moving scene; no
long route or full repeated A/B is required without a new concern.

The current graphics executable, preset, latest verified save backup and warmed
cache are retained. This experiment uses separate save/cache copies and its
own pinned executable. The original Main and Quality launchers are unchanged.
Use `Play-Foxhound-Graphics.ps1` in `E:/GTA6-VIctory-Data/launchers` to return
to the previous graphics build after normal closure; keep later experimental
progress separate until a verified save return. The section test's helper is
`Play-Foxhound-Sections.ps1` in the same folder. Build with the experiment's
`build.ps1`. Neither helper closes a running game.

Consult `validation.json`, `remap-benchmark.log`, `build.json`, `latest-check.json`
and `result.json` in the evidence folder for actual results and pending gates.
An improvement in our original base does not establish one in Foxhound.

The exact port is `72949020a91cf3b940d874f2e1a623ad92364ea5`. The five targeted
correctness cases, release build and five-module import check passed. Runtime
confirmed the 6,236 MiB game pool became 3,118 sections of 2 MiB. The executable
is `D:/GTA6-VIctory-Builds/foxhound-sections-72949020a91c-20261130-193516/victory.exe`,
SHA256 `118D3FEA2C99D27D07972A2C67C85C428C58067973F5BE9DE2DA4AC750CE0C16`.

Neither synthetic size established a gain. A larger 4 GiB check was justified
because the initial 512 MiB example is below the production eligibility
threshold. Its cap-2 p99 was **104.9-112.5 microseconds**, versus **92.7-100.9**
with the cap off, with slightly worse medians too. No multi-millisecond stall
was reproduced. Both native results are preserved; do not promote this policy
on that evidence.

The initial ready report was graphics correct, in a car. The first 30-second
drive reported about 15.91 FPS, longest frame 127.6 ms. The user then reported
intermittent solid-green cars, soft/unloaded roads and black buildings and
requested a fresh two-minute recording. Those captures are separate files.
The second recording lasted 120.40 seconds; complete report windows cover
119 seconds / 1,688 reported frames, about **14.18 reported FPS**, with a longest
reported frame of **523.6 ms** and 185 reported frames over 100 ms. The route
and workload changed; this is not a comparison between settings or a global
merged percentile. The recorder initially wrote 119 into its requested-duration
field because of a PowerShell variable-name collision after recording. Original
metadata is archived; the corrected field is 120. The actual duration, raw logs,
frame counters and timestamps were unaffected; no gameplay rerun was needed.

In that exact two-minute segment, process CPU averaged about 81.57% across 12
logical CPUs. Private committed memory ranged from 30.85 to 32.11 GiB, while
the working set ranged from 21.03 to 22.42 GiB. These do not prove a leak,
physical-RAM exhaustion, PCIe saturation or an exclusive CPU bottleneck.

All 23 periodic texture-admission snapshots said room, with zero logged
device-loss or shader/pipeline failure in this segment. Texture refresh passes
repeatedly reached their time limit; the queue had 73-10,190 due slots and
logged five warnings about changed textures without an update notification,
then re-uploaded them. Warning logging is rate limited, so five is not a total
detection count. The queue includes slots outside the current view; its oldest age is not
automatically a visible texture's delay. These findings support investigating
texture scheduling/publication, without identifying a particular green car.

The inherited preset sets texture-stage time to 16 ms, early-pass time to 8 ms,
disables texture catch-up and enables non-waiting refreshes. Source also confirms
it intentionally omits two shaders: decal-heap relocations (`02384a60fda6f2d0`)
and heat haze/in-scattering (`731a39171b568298`). Their visual impact here has
not been isolated. The neutral placeholder is gray, so a green vehicle alone
does not prove that placeholder path. No settings were changed during either
capture. The section port stays experimental, with no confirmed FPS/dip gain or
attribution of the visual failures to this policy. The next gate is a reproducible
bad object and one isolated texture-policy or shader-fidelity comparison.

The user's follow-up is **“They stay wrong.”** Retain the initial graphics-correct
ready report and this later persistent-failure report. A same-executable cap-off
control at a repeatable bad location is the first comparison to isolate our
new section policy before changing the inherited texture or shader settings.
The current game is left under the user's control; no live settings were changed.
