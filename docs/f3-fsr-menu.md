# F3 FSR menu

This branch adds an in-game panel for the existing FSR modes. Double-click
**Play VIctory FSR Menu.cmd** on the Desktop, or start it with
`E:/GTA6-VIctory-Data/launchers/Play-Fsr-Menu.ps1` after closing any running
game normally. Main's existing executable and launch preset are preserved.

- **F3:** open or close the menu.
- **Up/Down or Left/Right:** choose Quality, Balanced or Performance.
- **Enter:** save the highlighted mode for the next launch.
- **Esc:** close, discarding a selection that was not saved with Enter.

The panel labels the running mode **ACTIVE**. Saving a different mode does
not change the running image: exit normally and use the same launcher again.
The title's FSR resource sizes, image patches and mode-specific image cache
are selected at startup. Live context/resource recreation is future work.
RT and frame generation have no entries in this menu. At 1080p, the current
FSR implementation supports only Quality; other rows are disabled.

While the panel is open, title keyboard, mouse and controller readings are
neutral. The close key remains captured until release, so Esc does not also
pause the game. Focus loss closes the panel. F4 retains the optional stats
overlay when this menu is enabled; native runs retain their legacy F3 HUD.

Preferences are tiny, versioned files in the selected run's data folder:
`victory-fsr-2560x1440.txt`, for example `v1 2560x1440 balanced`. Each output
has its own setting. Writes replace only this file through a temporary file;
invalid settings fall back to the launch preset with a log warning. Neither
game assets nor save contents are edited. The menu launcher records the
effective mode and preference hash in its JSON launch record.

The isolated run is under
`E:/GTA6-VIctory-Data/experiments/f3-fsr-menu-20261201`. It starts with a verified
30-file copy of Main saves. Original saves, executable identities and profile
are recorded in `preservation.json`; the independent initial save backup is
on D:. Rebuild with `Build-Fsr-Menu.ps1`; tools remain on E: and the warmed
compiler cache stays on D:.

The metralhas-red panel was an interaction reference, using the local snapshot
`d26154d6ab89f5e17d0e9fc7b0886ef1a9a1bc9fab667ecd24715847508533fe`.
Its Git metadata points to an absent worktree, so no upstream commit or URL
is claimed. Reference panel SHA256:
`af0624f9404ccd3e521b83839273314bba87da9785bf6f2fbb0181a68b282a46`.
This implementation extends our existing bitmap panel and changes the binding
to the requested F3. It uses immutable menu uploads retained by each command
list until GPU completion; the reference's timed upload-ring reuse is not
imported. Hidden menus perform no canvas construction or GPU copies.

The corrected release at `d0bb01755c3d290c4cf200c712ac7f2143cb20fc` passed a
short user check: scene and panel looked correct, arrows selected modes, and
Enter saved successfully. Runtime logs and the preference file confirm the
saved mode; the launcher plan confirms it applies next time. Four controller,
preference and nonblocking-lock tests passed; six unchanged canvas checks and
five actual-image FSR checks cover the existing rendering/profile logic.

The first release stayed white. A menu-disabled restart loaded, and the
corrected enabled release then loaded. Input now polls held keys independently
of title window messages, and both menu input/state reads skip a busy lock.
The exact white-screen cause is unproved because cache warming/restart order
also changed. Both dated launches and the initial executable are retained.
There has been no long gameplay test or measured FPS comparison for this UI.

This is a settings feature, with no FPS improvement claim. Test/build and
in-game evidence are maintained in the experiment ledger and desktop guide.
For rollback, exit normally and use `Play-Local.ps1 -Build Main`. The original
source checkpoint is `36d592350703d36897e27a863bcb2142470607a6` on
`codex/backup-main-before-f3-menu-20261201`.
