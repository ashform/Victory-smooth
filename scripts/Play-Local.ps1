param(
    [ValidateSet('Main','Confirmed','LatestBuild')][string]$Build = 'Main',
    [ValidateSet('Launch','Check','Plan')][string]$Mode = 'Launch',
    [string]$StatePath,
    [string]$BuildManifest
)
$ErrorActionPreference = 'Stop'
if (-not $StatePath) {
    $StatePath = Join-Path $PSScriptRoot 'project-state.json'
    if (-not (Test-Path -LiteralPath $StatePath)) { $StatePath = Join-Path (Split-Path -Parent $PSScriptRoot) 'docs/project-state.json' }
}
$state = Get-Content -LiteralPath $StatePath -Raw | ConvertFrom-Json
$profile = Get-Content -LiteralPath $state.runtime_profile -Raw | ConvertFrom-Json
$selected = if ($Build -eq 'Confirmed') { $state.builds.confirmed } else { $state.builds.main }
if ($Build -eq 'LatestBuild') {
    $manualManifest = if ($BuildManifest) { $BuildManifest } else { $state.latest_manual_build }
    if (-not (Test-Path -LiteralPath $manualManifest)) { throw 'Build a branch first with Build-Local.ps1.' }
    $selected = Get-Content -LiteralPath $manualManifest -Raw | ConvertFrom-Json
    if ($Mode -eq 'Launch' -and -not $selected.loader_check_passed) { throw 'The latest build did not pass its import check.' }
}
if ($Build -eq 'Main') {
    $runtimeTree = (& git -C $state.repo_path rev-parse main:crates).Trim()
    $appsTree = (& git -C $state.repo_path rev-parse main:apps).Trim()
    if ($runtimeTree -ne $selected.runtime_tree -or $appsTree -ne $selected.apps_tree) {
        throw 'Main source has changed since the recorded executable. Build it, then use -Build LatestBuild.'
    }
}
$settings = [ordered]@{}
foreach ($p in $profile.settings.PSObject.Properties) { $settings[$p.Name] = [string]$p.Value }
foreach ($flag in @('VICTORY_AB','VICTORY_DESCRIPTOR_BATCH','VICTORY_REFRESH_SETUP','VICTORY_REFRESH_COALESCE','VICTORY_ALLOCATOR_TRIM','VICTORY_REFRESH_SUMMARY','VICTORY_REFRESH_SUMMARY_TRACE')) { $settings.Remove($flag) }
if ($Build -ne 'Confirmed') { $settings['VICTORY_DESCRIPTOR_BATCH'] = '1' }
$manifest = [ordered]@{
    preset=$Build; mode=$Mode; executable=$selected.executable; executable_sha256=$selected.executable_sha256
    source_revision=$selected.source_revision; settings=$settings; console=$profile.console
    game_executable=$profile.game_executable; data_dir=$profile.data_dir; cache_dir=$profile.cache_dir
    runtime_root=$state.local_runtime; backup_root=$state.save_backups
}
if ($Mode -eq 'Plan') { $manifest | ConvertTo-Json -Depth 8; return }
if ((Get-FileHash -LiteralPath $selected.executable -Algorithm SHA256).Hash -ne $selected.executable_sha256) { throw 'The executable changed; rebuild or restore its recorded copy.' }
if ($Mode -eq 'Launch' -and @(Get-Process victory -ErrorAction SilentlyContinue).Count) { throw 'Close the game normally before starting another copy.' }
if ([IO.Path]::GetFullPath($profile.data_dir) -ne [IO.Path]::GetFullPath($state.canonical_saves)) { throw 'The save directory differs from the recorded project saves.' }
if ($settings.VICTORY_OUTPUT -ne '2560x1440' -or $settings.VICTORY_LIST_RAW_TWINS -ne '1' -or $settings.VICTORY_UI_PLANE -ne '1') { throw 'The recorded 1440p graphics settings have changed. Update the guide/profile before launching.' }
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
New-Item -ItemType Directory -Force -Path $state.local_runtime,$state.runtime_temp | Out-Null
if ($Mode -eq 'Launch') {
    # One complete, verified backup before execution; never delete older saves.
    $backup = Join-Path $state.save_backups ($stamp + '-' + $Build)
    $bytes = (Get-ChildItem -LiteralPath $profile.data_dir -Recurse -File | Measure-Object Length -Sum).Sum
    if ((Get-PSDrive D).Free -lt ($bytes + 64MB)) { throw 'D: needs more room for a verified save backup.' }
    New-Item -ItemType Directory -Force -Path $backup | Out-Null
    $copy = Join-Path $backup 'data'
    Copy-Item -LiteralPath $profile.data_dir -Destination $copy -Recurse
    $prefix = (Resolve-Path -LiteralPath $profile.data_dir).Path.TrimEnd('\') + '\'
    $files = @(Get-ChildItem -LiteralPath $profile.data_dir -Recurse -File | Sort-Object FullName | ForEach-Object {
        $relative = $_.FullName.Substring($prefix.Length)
        $hash = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
        if ((Get-FileHash -LiteralPath (Join-Path $copy $relative) -Algorithm SHA256).Hash -ne $hash) { throw "Save backup verification failed: $relative" }
        [ordered]@{path=$relative; bytes=$_.Length; sha256=$hash}
    })
    if (@(Get-ChildItem -LiteralPath $copy -Recurse -File).Count -ne $files.Count) { throw 'Save backup file counts differ.' }
    [ordered]@{source=$profile.data_dir; backup=$copy; executable=$selected.executable; sha256=$selected.executable_sha256; files=$files} | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $backup 'backup.json') -Encoding UTF8
    $manifest.save_backup = $copy
}
foreach ($item in @(Get-ChildItem Env:VICTORY_*)) { Remove-Item -LiteralPath "Env:$($item.Name)" }
foreach ($key in $settings.Keys) { Set-Item -LiteralPath "Env:$key" -Value $settings[$key] }
$env:VICTORY_GAME_DIR = Split-Path -Parent $profile.game_executable
$env:VICTORY_DATA_DIR = $profile.data_dir
$env:VICTORY_CACHE_DIR = $profile.cache_dir
$env:TEMP = $state.runtime_temp
$env:TMP = $env:TEMP
$env:RUST_LOG = 'info'
$log = Join-Path $state.local_runtime ($stamp + '-' + $Build + '-' + $Mode)
$arguments = @('run',('"' + $profile.game_executable + '"'),'--console',$profile.console)
if ($Mode -eq 'Launch') { $arguments += '--execute' }
$start = @{FilePath=$selected.executable; ArgumentList=$arguments; WorkingDirectory=$env:VICTORY_GAME_DIR; RedirectStandardOutput="$log.stdout.log"; RedirectStandardError="$log.stderr.log"; PassThru=$true; WindowStyle=$(if ($Mode -eq 'Launch') {'Normal'} else {'Hidden'})}
if ($Mode -eq 'Check') { $start.Wait = $true }
$game = Start-Process @start
$manifest.pid = $game.Id
$manifest.started_at = (Get-Date).ToString('o')
$manifest.stdout = "$log.stdout.log"
$manifest.stderr = "$log.stderr.log"
if ($Mode -eq 'Check') { $game.Refresh(); $manifest.exit_code = $game.ExitCode }
$manifest | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath "$log.json" -Encoding UTF8
$manifest | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $state.local_runtime ('latest-' + $Mode.ToLowerInvariant() + '.json')) -Encoding UTF8
if ($Mode -eq 'Launch') { Write-Host "Started $Build. Save backup: $($manifest.save_backup)"; Write-Host "Logs: $log.stderr.log" }
else { $manifest | ConvertTo-Json -Depth 8 }
if ($Mode -eq 'Check' -and $game.ExitCode -ne 0) { throw "Import check failed: $($game.ExitCode). Read $log.stderr.log" }
