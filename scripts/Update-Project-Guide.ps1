param([string]$RepoPath = (Split-Path -Parent $PSScriptRoot))
$ErrorActionPreference = 'Stop'
$stateFile = Join-Path $RepoPath 'docs/project-state.json'
if (-not (Test-Path -LiteralPath $stateFile)) { $stateFile = Join-Path $PSScriptRoot 'project-state.json' }
if (-not (Test-Path -LiteralPath $stateFile)) { throw 'Project state is missing. Restore main or use the preserved launcher folder.' }
$state = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
$desktop = [Environment]::GetFolderPath('Desktop')
if (-not (Test-Path -LiteralPath $desktop -PathType Container)) { throw 'The Windows desktop folder was not found.' }
$guide = Join-Path $desktop $state.desktop_guide_name
$launchers = $state.launcher_folder
New-Item -ItemType Directory -Force -Path $launchers | Out-Null
# Preserve runnable helpers outside the checkout, so source rollback cannot
# remove the confirmed launcher or the build/guide instructions.
foreach ($name in @('Play-Local.ps1','Build-Local.ps1','Update-Project-Guide.ps1','Start-Quality-Diagnostics.ps1','Record-Gameplay.ps1','Mark-Gameplay.ps1','Analyze-Gameplay.py','Play-Foxhound-Trial.ps1','Play-Foxhound-Graphics.ps1','Play-Foxhound-Sections.ps1','Play-Foxhound-Visuals.ps1','Play-Foxhound-Visual-Audio.ps1','Build-Quality-Foxhound-Stack.ps1','Play-Quality-Foxhound-Stack.ps1','Build-Quality-Foxhound-Balanced.ps1','Play-Quality-Foxhound-Balanced.ps1','Build-Quality-Foxhound-1080p.ps1','Play-Quality-Foxhound-1080p.ps1','Build-Fsr-Menu.ps1','Play-Fsr-Menu.ps1')) {
    $from = Join-Path $PSScriptRoot $name
    $to = Join-Path $launchers $name
    if ([IO.Path]::GetFullPath($from) -ne [IO.Path]::GetFullPath($to)) { Copy-Item -LiteralPath $from -Destination $to }
}
$stateCopy = Join-Path $launchers 'project-state.json'
if ([IO.Path]::GetFullPath($stateFile) -ne [IO.Path]::GetFullPath($stateCopy)) { Copy-Item -LiteralPath $stateFile -Destination $stateCopy }
function Git-Text([string[]]$arguments) {
    $output = @(& git -C $RepoPath @arguments 2>$null)
    if ($LASTEXITCODE -eq 0) { return ($output -join "`n").Trim() }
    return '(not available in this checkout)'
}
$main = Git-Text @('rev-parse','main')
$current = Git-Text @('branch','--show-current')
$time = [TimeZoneInfo]::ConvertTimeBySystemTimeZoneId([DateTimeOffset]::UtcNow,'India Standard Time').ToString('yyyy-MM-dd HH:mm:ss') + ' IST'
$catalogFile = Join-Path $RepoPath 'docs/bottleneck-samples.json'
if (-not (Test-Path -LiteralPath $catalogFile)) { $catalogFile = Join-Path $PSScriptRoot 'bottleneck-samples.json' }
$bottleneckGuide = $null
if (Test-Path -LiteralPath $catalogFile) {
    $catalog = Get-Content -LiteralPath $catalogFile -Raw | ConvertFrom-Json
    if ($catalog.schema_version -ne 1) { throw 'Unsupported bottleneck catalog schema.' }
    $catalogCopy = Join-Path $launchers 'bottleneck-samples.json'
    # A source rollback must not replace newer evidence preserved outside Git.
    if ((Test-Path -LiteralPath $catalogCopy) -and [IO.Path]::GetFullPath($catalogFile) -ne [IO.Path]::GetFullPath($catalogCopy)) {
        $preservedCatalog = Get-Content -LiteralPath $catalogCopy -Raw | ConvertFrom-Json
        if ($preservedCatalog.schema_version -eq 1 -and [DateTimeOffset]$preservedCatalog.updated_ist -gt [DateTimeOffset]$catalog.updated_ist) {
            $catalog = $preservedCatalog
            $catalogFile = $catalogCopy
        }
    }
    if ([IO.Path]::GetFullPath($catalogFile) -ne [IO.Path]::GetFullPath($catalogCopy)) { Copy-Item -LiteralPath $catalogFile -Destination $catalogCopy }
    $bottleneckGuide = Join-Path $desktop 'VIctory Bottleneck Samples.txt'
    $recordLines = @(
        'VICTORY - BOTTLENECK SAMPLES AND FORK REVIEW REFERENCE'
        "Evidence updated: $($catalog.updated_ist)"
        "Summary generated: $time; main: $main"
        'PC: Ryzen 5 7600 / RX 7800 XT 16 GiB / 32 GiB RAM'
        $catalog.purpose
        $catalog.normal_profile
        'ms = milliseconds; GiB = memory size. Worker totals overlap and are not frame time.'
        ''; 'INTERPRETATION'
        foreach ($item in $catalog.interpretation) { '* ' + $item }
        ''; 'TARGETS TO MATCH WHEN REVIEWING FORKS / PRS'
        foreach ($target in $catalog.targets) {
            "[$($target.id)] $($target.priority): $($target.status)"
            '  Relevant code: ' + $target.fork_match
            '  Samples: ' + ($target.samples -join ', ')
        }
        if ($catalog.PSObject.Properties.Name -contains 'review_candidates') {
            ''; 'LATEST FORK CANDIDATES (reference only until implemented and checked)'
            foreach ($candidate in $catalog.review_candidates) {
                "[$($candidate.id)] $($candidate.priority): $($candidate.verdict)"
                '  Source: ' + $candidate.upstream
            }
        }
        ''; 'NORMAL BASELINES (latest diagnostic is not automatically a baseline)'
        foreach ($item in $catalog.normal_baseline_by_scene.PSObject.Properties) { "* $($item.Name): $($item.Value)" }
        ''; 'RUN CONTEXTS'
        foreach ($run in $catalog.runs) {
            "[$($run.id)] $($run.branch) / $($run.runtime_commit); $($run.console), $($run.output), DRED=$($run.dred), GPU_TIMING=$($run.gpu_timing)"
            '  ' + $run.context
            '  Exact executable/settings: ' + $run.launch
        }
        ''; 'SAMPLES BY SCENE'
        foreach ($sample in $catalog.samples) {
            "[$($sample.id)] $($sample.scene) / $($sample.quality); run=$($sample.run)"
            '  Window: ' + $sample.window
            '  Measures: ' + (($sample.metrics.PSObject.Properties | ForEach-Object { "$($_.Name)=$($_.Value)" }) -join '; ')
            if ($sample.PSObject.Properties.Name -contains 'observation') { '  Observation: ' + $sample.observation }
            if ($sample.PSObject.Properties.Name -contains 'visual') { '  Graphics: ' + $sample.visual }
            '  Limit: ' + $sample.limit
            '  Evidence: ' + $sample.source
        }
        ''; 'DECISIONS TO REUSE'
        foreach ($decision in $catalog.decisions) { "* $($decision.patch_id): $($decision.verdict)" }
        ''; 'COVERAGE GAPS'
        foreach ($item in $catalog.coverage_gaps) { '* ' + $item }
        ''; 'WORKFLOW AND COST PREFERENCE'
        $catalog.review_rule; $catalog.maintenance; $catalog.cost_policy
        "Canonical data: $catalogFile"
        "Preserved copy outside Git: $catalogCopy"
        'Refresh VIctory Guide.cmd regenerates both desktop records. This does not record or change the game.'
    )
    $recordLines | Set-Content -LiteralPath $bottleneckGuide -Encoding UTF8
}
$lines = [Collections.Generic.List[string]]::new()
function Line([string]$value = '') { $lines.Add($value) }
function Heading([string]$value) { Line ''; Line $value; Line ('-' * $value.Length) }
Line 'VICTORY - PROJECT GUIDE AND ROLLBACK RECORD'
Line "Updated: $time"
Line "PC: $($state.machine)"
Line "Source: $($state.repo_path)"
Line "Private repository: $($state.private_repo)"
Line "Current main commit: $main"
Line "Checkout inspected for this update: $RepoPath ($current)"
Line ('Checkout HEAD: ' + (Git-Text @('rev-parse','HEAD')))
if ($state.PSObject.Properties.Name -contains 'fsr_menu') {
    Heading 'F3 IN-GAME FSR MENU'
    Line $state.fsr_menu.status
    Line 'F3 opens/closes. Arrow keys select Quality, Balanced or Performance. Enter saves; Esc closes without saving an unconfirmed selection.'
    Line 'Saved settings apply after a normal game exit and relaunch. The running mode is labelled ACTIVE. RT and frame generation are not part of this menu.'
    Line ('Branch: ' + $state.fsr_menu.branch)
    Line ('Start: powershell -ExecutionPolicy Bypass -File "' + $state.fsr_menu.launch_script + '"')
    Line ('Build: powershell -ExecutionPolicy Bypass -File "' + $state.fsr_menu.build_script + '"')
    Line ('Preferences: ' + $state.fsr_menu.preference)
    Line ('Rollback: close normally and use Main; source checkpoint ' + $state.fsr_menu.recovery_revision)
}
if ($state.PSObject.Properties.Name -contains 'recent_experiment') {
    Heading 'LATEST EXPERIMENT'
    Line $state.recent_experiment.name
    Line $state.recent_experiment.status
    Line $state.recent_experiment.settings
    Line $state.recent_experiment.comparison_limit
    Line ("Evidence: " + $state.recent_experiment.evidence)
    if ($state.recent_experiment.PSObject.Properties.Name -contains 'source_revision') {
        Line ('Experiment source commit: ' + $state.recent_experiment.source_revision)
    }
    if ($state.recent_experiment.PSObject.Properties.Name -contains 'launch_script') {
        Line ('Run this trial after closing the game normally: powershell -ExecutionPolicy Bypass -File "' + $state.recent_experiment.launch_script + '"')
        Line ('Build this pinned trial: powershell -ExecutionPolicy Bypass -File "' + $state.recent_experiment.build_script + '"')
        Line ('Trial executable: ' + $state.recent_experiment.executable)
        Line ('Trial saves are separate. Latest test saves stay there until a verified return to another preset.')
    }
    if ($state.recent_experiment.PSObject.Properties.Name -contains 'recovery_revision') {
        Line ('Previous source branch: ' + $state.recent_experiment.recovery_branch)
        Line ('Previous source recovery commit: ' + $state.recent_experiment.recovery_revision)
    }
    if ($state.recent_experiment.PSObject.Properties.Name -contains 'recovery_launcher') {
        Line ('Previous Foxhound preset after normal closure: powershell -ExecutionPolicy Bypass -File "' + $state.recent_experiment.recovery_launcher + '"')
        Line ('Previous executable: ' + $state.recent_experiment.recovery_executable)
    }
    Line 'Main/Confirmed desktop launchers retain the recorded default settings unless explicitly changed below.'
}
if ($state.PSObject.Properties.Name -contains 'tiered_memory') {
    Heading 'EXPERIMENTAL TIERED MEMORY MANAGER'
    Line $state.tiered_memory.status
    Line ('Branch: ' + $state.tiered_memory.branch)
    Line $state.tiered_memory.stage
    Line ('Test launcher: ' + $state.tiered_memory.test_launcher)
    Line ('Normal Quality rollback: ' + $state.tiered_memory.rollback_launcher)
    Line ('Test saves (separate): ' + $state.tiered_memory.test_saves)
    Line ('Main recovery: ' + $state.tiered_memory.rollback_main)
    Line ('Quality recovery: ' + $state.tiered_memory.rollback_quality)
    Line ('Report: ' + $state.tiered_memory.report)
    Line ('Evidence and preservation: ' + $state.tiered_memory.evidence)
}
if ($state.PSObject.Properties.Name -contains 'recent_research') {
    Heading 'PC MEMORY ARCHITECTURE RESEARCH'
    Line $state.recent_research.status
    Line $state.recent_research.memory_budget_note
    Line $state.recent_research.recommendation
    Line ('Report: ' + $state.recent_research.report)
    Line ('Evidence: ' + $state.recent_research.evidence)
}
if ($state.PSObject.Properties.Name -contains 'team_review') {
    Heading 'LATEST TEAM REVIEW AND NEXT WORK'
    Line $state.team_review.status
    foreach ($item in $state.team_review.ranking) { Line ('* ' + $item) }
    Line ('Report: ' + $state.team_review.report)
    Line ('Evidence: ' + $state.team_review.evidence)
    Line $state.team_review.limits
}
if ($state.PSObject.Properties.Name -contains 'best_current_candidate') {
    $candidate = $state.best_current_candidate
    Heading 'PROMISING PLAY BUILD - PRESERVED SEPARATELY'
    Line $candidate.name
    Line $candidate.status
    Line ("Desktop launcher: " + $candidate.desktop_launcher)
    Line ("Runtime branch / commit: " + $candidate.branch + ' / ' + $candidate.runtime_commit)
    Line ("Recovery branch: " + $candidate.recovery_branch)
    Line ("Executable: " + $candidate.executable)
    Line ("SHA-256: " + $candidate.executable_sha256)
    Line ("Preset: " + $candidate.profile)
    Line ("Source worktree: " + $candidate.source_worktree)
    Line 'To rebuild this candidate, close the game normally, then run:'
    Line ('powershell.exe -NoProfile -ExecutionPolicy Bypass -File "' + $candidate.build_script + '"')
    Line $candidate.observation
    Line $candidate.limit
    Line ("Evidence: " + $candidate.evidence)
    Line 'Close the game normally before changing builds. Main/Confirmed remain available through their existing launchers.'
}
Heading 'QUICK START - NO REBUILD NEEDED'
Line '1. Save and close any running game normally.'
Line '2. Double-click Play VIctory Main.cmd on the desktop for merged main.'
Line '3. If something looks worse, close it and use Play VIctory Confirmed.cmd.'
Line '4. The launcher backs up your saves on D: before starting either build.'
Line 'Your already-open game is left alone when this guide is refreshed.'
Line ''
Line 'PowerShell alternative for merged main:'
Line "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$launchers\Play-Local.ps1`" -Build Main"
Line 'PowerShell alternative for the confirmed fallback:'
Line "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$launchers\Play-Local.ps1`" -Build Confirmed"
Heading 'WHAT IS MERGED AND WHAT RUNS'
Line $state.merge.patch
Line $state.merge.status
Line $state.merge.code_default
Line "Merge commit: $($state.merge.commit)"
Line 'The Main launcher enables batching continuously. There is no off/on test cycling.'
Line 'The separate confirmed executable remains the broadest-tested fallback.'
Line "Main executable: $($state.builds.main.executable)"
Line "Main executable source: $($state.builds.main.source_revision)"
Line "Main executable SHA-256: $($state.builds.main.executable_sha256)"
Line "Coverage: $($state.builds.main.coverage)"
Line ''
Line "Settings: $($state.current_settings)"
Line 'The executable was compiled before the merge; its runtime code exactly matches the merged runtime. Documentation-only commits do not require another build.'
Heading 'BEST-TESTED FALLBACK AND FAST ROLLBACK'
Line "Fallback branch: $($state.best_tested.branch)"
Line "Fallback runtime commit: $($state.best_tested.runtime_commit)"
Line "Source rollback branch: $($state.merge.rollback_branch)"
Line "Source rollback commit: $($state.merge.rollback_commit)"
Line "Confirmed executable: $($state.builds.confirmed.executable)"
Line "Confirmed SHA-256: $($state.builds.confirmed.executable_sha256)"
Line $state.best_tested.fps
Line $state.best_tested.reason
Line 'FPS numbers from different scenes/runs do not rank builds fairly. Use within-test comparisons for small differences.'
Line 'Fast rollback: close the game and use the Confirmed desktop launcher. No Git changes or reinstall are needed.'
Line 'Switching a Git branch alone does not change an already-built EXE.'
Line ''
Line 'Optional SOURCE recovery, preserving main (PowerShell):'
Line "Set-Location `"$($state.repo_path)`""
Line "git switch -c codex/recovery-confirmed-$(Get-Date -Format 'yyyyMMdd-HHmmss') $($state.merge.rollback_commit)"
Line 'Choose a new recovery branch name if that name already exists. Keep your uncommitted edits before switching; never use reset --hard for this workflow.'
Line 'Then build that checkout using the preserved E: helper below, and play LatestBuild.'
Heading 'BUILD A BRANCH YOURSELF'
Line 'Close the game first. A build needs RAM, but it does not copy the 208 GB game folder.'
Line 'Main: double-click Build VIctory Current Branch.cmd. It builds the branch currently checked out in D:\GTA6-xbox.'
Line 'After a successful build, double-click Play VIctory Latest Build.cmd.'
Line 'The compiler prints the source branch, exact commit, new EXE path and any error.'
Line 'It keeps older executables and verifies imports before publishing the latest build.'
Line ''
Line 'PowerShell build command:'
Line "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$launchers\Build-Local.ps1`" -SourcePath `"$($state.repo_path)`""
Line 'Run the result:'
Line "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$launchers\Play-Local.ps1`" -Build LatestBuild"
Line 'To build an existing experiment in another worktree, pass that worktree folder to -SourcePath. Use git worktree list to see which branch owns each folder.'
Line 'Example for the preserved descriptor experiment:'
Line "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$launchers\Build-Local.ps1`" -SourcePath `"E:\GTA6-VIctory-Data\worktrees\texture-streaming`""
Line 'Tracked code edits must be committed or stashed first so every build has an exact recovery commit.'
Line 'Build uses the existing Rust/MSVC tools on E:, optimized diag settings, two build jobs and cached dependencies. No administrator window or new install is required.'
Line 'New EXEs and manifests: D:\GTA6-VIctory-Builds\<branch>-<commit>-<time>\'
Line 'Compiler cache: D:\GTA6-xbox\target\refresh-summary-build'
Line 'Build TEMP: D:\GTA6-VIctory-Temp\manual-build'
Line 'A successful compile/import check is not proof of good graphics or FPS in every scene.'
if (Test-Path -LiteralPath $state.latest_manual_build) {
    $latest = Get-Content -LiteralPath $state.latest_manual_build -Raw | ConvertFrom-Json
    Line ''
    Line "Latest manual build: $($latest.branch) at $($latest.source_revision)"
    Line "Latest manual EXE: $($latest.executable)"
    Line "Import check passed: $($latest.loader_check_passed); gameplay tested: $($latest.gameplay_tested)"
} else { Line 'No manual build has been published by this new helper yet. Main/Confirmed are already available.' }
Heading 'WHAT VICTORY.EXE DOES'
Line 'VIctory is the compatibility program. It loads your Xbox game executable and translates the supported system/graphics calls for Windows and your GPU.'
Line 'It uses the game files already on D:. The repository and VIctory EXE do not contain the full game or its assets.'
Line 'Use the desktop launcher instead of double-clicking victory.exe: the launcher supplies the game path, saved graphics settings, cache and save folder.'
Line 'A loading/black screen can appear while the game loads resources. The window title shows recent FPS and draw counts; menu/loading FPS is not gameplay performance.'
Line 'A loader/import CHECK loads and verifies the modules without starting gameplay. An executing launch starts the game.'
Line 'Normal launch uses your existing canonical saves. Confirmed fallback changes the compatibility executable, not your game progress.'
Heading 'FILES, SAVES AND LOGS'
if ($state.PSObject.Properties.Name -contains 'storage_maintenance') {
    Line $state.storage_maintenance.summary
    Line ('Cleanup report: ' + (Join-Path $RepoPath $state.storage_maintenance.report))
    Line 'Old E: compiler intermediates can be regenerated. Published runtime executables and the warmed D: compiler cache remain available.'
    Line ''
}
if ($state.builds.main.runtime_profile) {
    Line "Main runtime profile: $($state.builds.main.runtime_profile)"
    Line "Main saves: $($state.builds.main.data_dir)"
    Line "Confirmed legacy profile: $($state.runtime_profile)"
    Line "Confirmed legacy saves: $($state.canonical_saves)"
} else {
    Line "Runtime profile: $($state.runtime_profile)"
    Line "Current saves: $($state.canonical_saves)"
}
Line "New launcher save backups: $($state.save_backups)"
Line "Last experiment's original-save backup: $($state.last_save_backup)"
Line "New launch logs: $($state.local_runtime)"
Line "Experiment logs/results: $($state.evidence)"
Line "Fork/source reviews: $($state.reviews)"
Line 'Each new launcher run stores the chosen EXE hash and backup location in a JSON launch record. Keep that record when reporting a crash.'
Line 'To restore older progress, close the game first, preserve the current save folder, and copy the chosen backup data folder back. Confirmed-executable rollback does not require restoring an older save.'
Heading 'BIGGEST UNRESOLVED ISSUES'
foreach ($item in $state.issues) { Line ('* ' + $item) }
if ($bottleneckGuide) {
    Heading 'BOTTLENECK SAMPLES AND REVIEW SHORTCUT'
    Line "Scene-specific evidence and prior decisions: $bottleneckGuide"
    Line "Canonical data: $catalogFile"
    Line 'Consult relevant sample/target IDs before fork/PR review. Keep normal runs separate from intrusive diagnostics.'
    Line 'Reuse evidence and the smallest meaningful check; do not repeat long no-gain tests without a changed hypothesis.'
}
Heading 'PROMISING NEXT IMPROVEMENTS'
foreach ($item in $state.promising) { Line ('* ' + $item) }
Heading 'BRANCH RESULTS AND PINNED RECOVERY COMMITS'
foreach ($item in $state.branches) {
    Line ''
    Line $item.branch
    Line ('  Recorded commit: ' + $item.commit)
    Line ('  ' + $item.status)
}
Heading 'KEEP THIS GUIDE CURRENT'
Line 'Repository source of truth: docs\project-state.json plus docs\patch-experiments.json. The desktop TXT is generated from those records and current Git references.'
Line 'Our branch/build/merge/rollback work must update the records and refresh this guide; AGENTS.md records that instruction. Build-Local refreshes it after a successful build.'
Line 'After manual Git changes, double-click Refresh VIctory Guide.cmd, or run:'
Line "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$launchers\Update-Project-Guide.ps1`" -RepoPath `"$($state.repo_path)`""
Line 'This is a dated project record, not a background recorder. Refresh it to show later manual changes.'
$lines | Set-Content -LiteralPath $guide -Encoding UTF8
$commands = @(
    @{Name='Play VIctory Main.cmd'; Script='Play-Local.ps1'; Args='-Build Main'; Pause=$false},
    @{Name='Play VIctory Confirmed.cmd'; Script='Play-Local.ps1'; Args='-Build Confirmed'; Pause=$false},
    @{Name='Play VIctory Latest Build.cmd'; Script='Play-Local.ps1'; Args='-Build LatestBuild'; Pause=$false},
    @{Name='Build VIctory Current Branch.cmd'; Script='Build-Local.ps1'; Args=('-SourcePath "' + $state.repo_path + '"'); Pause=$true},
    @{Name='Refresh VIctory Guide.cmd'; Script='Update-Project-Guide.ps1'; Args=('-RepoPath "' + $state.repo_path + '"'); Pause=$false}
)
if (($state.PSObject.Properties.Name -contains 'best_current_candidate') -and
    (Test-Path -LiteralPath (Join-Path $launchers 'Play-Metralhas-Sections.ps1'))) {
    $commands += @{Name='Play VIctory Metralhas Test.cmd'; Script='Play-Metralhas-Sections.ps1'; Args=''; Pause=$false}
}
if (Test-Path -LiteralPath (Join-Path $launchers 'Play-Main-FSR.ps1')) {
    $commands += @{Name='Play VIctory Main FSR Quality.cmd'; Script='Play-Main-FSR.ps1'; Args=''; Pause=$false}
}
if (($state.PSObject.Properties.Name -contains 'fsr_menu') -and (Test-Path -LiteralPath (Join-Path $launchers 'Play-Fsr-Menu.ps1'))) {
    $commands += @{Name='Play VIctory FSR Menu.cmd'; Script='Play-Fsr-Menu.ps1'; Args=''; Pause=$false}
    $commands += @{Name='Build VIctory FSR Menu.cmd'; Script='Build-Fsr-Menu.ps1'; Args=''; Pause=$true}
}
if (Test-Path -LiteralPath (Join-Path $launchers 'Play-Main-FSR-1440p.ps1')) {
    $commands += @{Name='Play VIctory Main FSR 1440p.cmd'; Script='Play-Main-FSR-1440p.ps1'; Args=''; Pause=$false}
}
if (Test-Path -LiteralPath (Join-Path $launchers 'Play-Main-FSR-1440p-Performance.ps1')) {
    $commands += @{Name='Play VIctory Main FSR Performance.cmd'; Script='Play-Main-FSR-1440p-Performance.ps1'; Args=''; Pause=$false}
}
if (Test-Path -LiteralPath (Join-Path $launchers 'Play-Main-FSR-1440p-FG.ps1')) {
    $commands += @{Name='Play VIctory Quality 1440p FG.cmd'; Script='Play-Main-FSR-1440p-FG.ps1'; Args=''; Pause=$false}
}
foreach ($command in $commands) {
    $path = Join-Path $desktop $command.Name
    $script = Join-Path $launchers $command.Script
    $text = "@echo off`r`npowershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$script`" $($command.Args)`r`n"
    $text += if ($command.Pause) { "pause`r`n" } else { "if errorlevel 1 pause`r`n" }
    [IO.File]::WriteAllText($path,$text,[Text.Encoding]::ASCII)
}
[ordered]@{guide=$guide;bottleneck_summary=$bottleneckGuide;updated_at=$time;main_commit=$main;checkout_branch=$current;launcher_folder=$launchers;desktop_commands=@($commands | ForEach-Object Name)} | ConvertTo-Json -Depth 4
