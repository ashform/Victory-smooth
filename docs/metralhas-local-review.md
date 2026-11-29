# Local metralhas-red trial

The user supplied `E:/metralhas-red` and asked to try it before continuing
snapshot overlap. Main's runtime and the unmerged snapshot experiment are
preserved. No foreign runtime code is merged into our base.

The root is the no-RT source; `rt-dxr/` is a separate implementation. Its
`.git` file points at an absent author worktree, so no authentic remote or HEAD
can be recovered locally. The exact unmodified compiled source is pinned by
the 251-file manifest in `source-identity.json`, aggregate SHA-256
`d26154d6ab89f5e17d0e9fc7b0886ef1a9a1bc9fab667ecd24715847508533fe`.
Upstream revision is unknown; this hash is not a Git commit.

The no-RT source was built offline using existing E: Rust/MSVC and the warmed
D: compiler cache, with a distinct loader compiler-root identity. No installer
or prebuilt executable was run. External locked dependencies match ours.
Both build scripts examined fingerprint source files and emit Cargo directives;
the reviewed configuration has no custom executable runner. The app's process
launches are in its warm helper; networking HLE retains loopback checks.
This is a targeted execution-path review, not a comprehensive security audit.

Build succeeded with six unused-code warnings. All five game modules passed
loader checks with zero missing imports. Snapshot executable:
`D:/GTA6-VIctory-Builds/metralhas-red-d26154d6ab89-20261129-135017/victory.exe`,
SHA-256 `A5B920A7F6F52FBB9ADC7F06234F09B443CE157CA8B4E48454EB6E982A3F4E25`.

Relevant mechanisms are `PORT_ALL` (broader direct access to title page-backed
regions), in-place raw constants, descriptor journal/view reuse, parallel list
translation and less frequent hashing of textures whose guards saw no write.
These correspond to our preparation, snapshot/copy and memory/streaming
targets. They have wider remap/coherency/lifetime requirements than a small
lookup optimization. The first run does not isolate which feature helps.

The fork author's published preset combines Series S/X choices, FSR/FG, RT
variants and a 1 MiB limit above which shader writes are not returned to title
memory. Foreign FPS claims and working-set claims are not our results. This
initial trial uses Series X, no RT/FSR4/FG, and keeps required readbacks enabled
(no `GPU_BACK_MAX_KB`, `WC_NO_BACK=0`). It retains authored ten translation
threads initially; that was tuned on an 8-core/16-thread CPU and may need a
smaller worker count on the 7600. No change to source was needed.

The fork lacks our separate 1440p HUD patch. To preserve interface proportions,
the trial keeps its 3840x2160 interface and uses its original 2/3 render scale
for a 2560x1440 3D scene, fitted to the window. Post-processing/output load is
different from Main; do not call this a matched native1440p FPS comparison.

Twenty-seven latest saves were copied and hash-verified, with another verified
backup before launch. The cache has isolated copies of image data and the known
shader catalogue, with fresh compiled shaders/pipelines so translator changes
cannot reuse our old generated output. Originals remain untouched.

The user reported a crash or loading stall. Initial check found the process
alive/responding, producing about 0.9 FPS / 1069 ms with 19,703 draws while
compiling new shaders/pipelines. No device-loss, allocation error, new crash log
or contemporaneous HAL15/display-reset event was found at that check. That is
a startup observation, not an open-world benchmark or proof of eventual recovery.
That initial report was a stall rather than an observed process exit. Startup
monitoring later reached 10-12 FPS but remained uneven as the workload changed.

## Loaded gameplay: mixed result

The user subsequently confirmed loading completed: Jason's face is missing and
the distant sea looks worse/low-resolution, while Jason's house looks better
than our build. They report roughly 2-3 FPS more with dips to about 3 FPS. This
is valuable visual/user evidence, not a measured matched FPS improvement.

A passive 30.027-second capture (six process samples, exact current location
unconfirmed) reported mean frame intervals 96.54 ms / 10.98 FPS, about 6,045
draws/frame, 30.02 ms preparation and 29.54 ms relay copy-back. Process private
memory averaged 27.683 GiB, working set 22.601 GiB, GPU dedicated 12.088 GiB and
shared 7.816 GiB. No renderer/shader error was logged in this window. The short
sample did not establish the cause of the reported 3 FPS dips.

The detailed drop reports repeatedly name `being made`; the five-second
reason rows average about 1,075 skipped uses/frame. The main frame rows instead
show 292 no-host-pipeline and 962 indirect drops/frame while their instantaneous
`being made` count is zero. These counters have distinct scopes/intervals;
retain the contradiction and do not sum them or claim every drop is compiling.
Indirect-clamp diagnostics report zero budget-exhausted records, so that budget
is not the demonstrated cause of the missing face. No specific failed shader
or setting has been tied to Jason or the sea.

The fresh cache now records roughly 2,200 used pipeline keys; it has not received
an offline warm pass. Resolving pending/omitted pipelines is the first useful
correctness gate before attributing graphics faults to the more invasive
in-place/raw-constant paths or descriptor-view reuse. Warming is not proven to
fix them. The source explicitly calls descriptor-view caching experimental
because the title may change the descriptor during a pass. Only change that
feature separately if the same defect survives cache preparation.

This is not a base replacement on current evidence. Keep the better house
report as a targeted rendering lead, preserve required readbacks and our known
tree/HUD fixes, and isolate mechanisms before any port. No FPS or memory-saving
claim is established. Different scenes/draw counts and 4K output prevent a
direct comparison with Main's 1440p samples.

Evidence/profile/launch helpers and logs:
`E:/GTA6-VIctory-Data/experiments/metralhas-red-20261129`.
The original setup defaults to C: and auto-closes first-run game windows;
the local trial instead uses the preserved launcher/backup behavior and E:
data/cache, with warmed build output and TEMP on D:.
