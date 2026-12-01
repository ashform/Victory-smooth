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
$selected = if ($Build -eq 'Confirmed') { $state.builds.confirmed } else { $state.builds.main }
if ($Build -eq 'LatestBuild') {
    $manualManifest = if ($BuildManifest) { $BuildManifest } else { $state.latest_manual_build }
    if (-not (Test-Path -LiteralPath $manualManifest)) { throw 'Build a branch first with Build-Local.ps1.' }
    $selected = Get-Content -LiteralPath $manualManifest -Raw | ConvertFrom-Json
    if ($Mode -eq 'Launch' -and -not $selected.loader_check_passed) { throw 'The latest build did not pass its import check.' }
}
# Main can use its promoted profile/data while Confirmed keeps its original settings.
$profilePath = if ($selected.runtime_profile) { $selected.runtime_profile } else { $state.runtime_profile }
$profile = Get-Content -LiteralPath $profilePath -Raw | ConvertFrom-Json
$expectedSaves = if ($selected.data_dir) { $selected.data_dir } else { $state.canonical_saves }
$runtimeRoot = if ($selected.local_runtime) { $selected.local_runtime } else { $state.local_runtime }
$runtimeTemp = if ($selected.runtime_temp) { $selected.runtime_temp } else { $state.runtime_temp }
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
$fsrMenu = $null
if ($selected.supports_fsr_menu -and $settings.VICTORY_FSR_MENU -ne '0') {
    $output = $settings.VICTORY_FSR_OUTPUT
    $preference = Join-Path $profile.data_dir ("victory-fsr-$output.txt")
    $fsrMenu = [ordered]@{enabled=$true; preference=$preference; preference_sha256=$null; applied=$false}
    if (Test-Path -LiteralPath $preference -PathType Leaf) {
        $preferenceBytes = (Get-Item -LiteralPath $preference).Length
        if ($preferenceBytes -le 128) { $fsrMenu.preference_sha256 = (Get-FileHash -LiteralPath $preference -Algorithm SHA256).Hash }
        $pattern = '\Av1\s+' + [regex]::Escape($output) + '\s+(quality|balanced|performance)\s*\z'
        if ($preferenceBytes -le 128 -and [IO.File]::ReadAllText($preference) -cmatch $pattern -and ($output -ne '1920x1080' -or $Matches[1] -eq 'quality')) {
            $settings['VICTORY_FSR_4K'] = $Matches[1]
            $settings['VICTORY_RENDER_SCALE'] = switch ($Matches[1]) { 'quality' {'0.6666667'} 'balanced' {'0.58823526'} 'performance' {'0.5'} }
            $fsrMenu.applied = $true
        } else { Write-Warning 'Ignoring an invalid FSR menu preference; keeping the launch preset.' }
    }
    $fsrMenu.active_mode = $settings.VICTORY_FSR_4K
}
$manifest = [ordered]@{
    preset=$Build; mode=$Mode; executable=$selected.executable; executable_sha256=$selected.executable_sha256
    source_revision=$selected.source_revision; settings=$settings; console=$profile.console
    game_executable=$profile.game_executable; data_dir=$profile.data_dir; cache_dir=$profile.cache_dir
    runtime_root=$runtimeRoot; runtime_temp=$runtimeTemp; backup_root=$state.save_backups
    runtime_profile=$profilePath; runtime_profile_sha256=(Get-FileHash -LiteralPath $profilePath -Algorithm SHA256).Hash
    fsr_menu=$fsrMenu
}
if ($Mode -eq 'Plan') { $manifest | ConvertTo-Json -Depth 8; return }
if ((Get-FileHash -LiteralPath $selected.executable -Algorithm SHA256).Hash -ne $selected.executable_sha256) { throw 'The executable changed; rebuild or restore its recorded copy.' }
if ($Mode -eq 'Launch' -and @(Get-Process victory -ErrorAction SilentlyContinue).Count) { throw 'Close the game normally before starting another copy.' }
if ([IO.Path]::GetFullPath($profile.data_dir) -ne [IO.Path]::GetFullPath($expectedSaves)) { throw 'The save directory differs from the recorded project saves.' }
if ($settings.VICTORY_OUTPUT -ne '2560x1440' -or $settings.VICTORY_LIST_RAW_TWINS -ne '1' -or $settings.VICTORY_UI_PLANE -ne '1') { throw 'The recorded 1440p graphics settings have changed. Update the guide/profile before launching.' }
if ($selected.requires_fsr_quality -and ($settings.VICTORY_FSR_4K -ne 'quality' -or $settings.VICTORY_FSR_OUTPUT -ne '2560x1440' -or $settings.VICTORY_FRAMEGEN -ne '0' -or $settings.VICTORY_NATIVE_RT -ne '0' -or $settings.VICTORY_TEXTURE_NO_WAIT -ne '0')) { throw 'Main requires the working 1440p FSR Quality and original texture policy.' }
if ($selected.supports_fsr_menu -and ($settings.VICTORY_FSR_4K -notin @('quality','balanced','performance') -or $settings.VICTORY_FSR_OUTPUT -ne '2560x1440' -or $settings.VICTORY_FRAMEGEN -ne '0' -or $settings.VICTORY_NATIVE_RT -ne '0' -or $settings.VICTORY_TEXTURE_NO_WAIT -ne '0')) { throw 'The FSR menu preset requires a supported 1440p mode, RT/FG off and the original texture policy.' }
if ($selected.provider_verification) {
    foreach ($file in (Get-Content -LiteralPath $selected.provider_verification -Raw | ConvertFrom-Json).files) {
        if ((Get-FileHash -LiteralPath $file.file -Algorithm SHA256).Hash.ToLowerInvariant() -ne $file.sha256.ToLowerInvariant()) { throw 'The preserved FSR provider identity changed.' }
    }
}
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
New-Item -ItemType Directory -Force -Path $runtimeRoot,$runtimeTemp | Out-Null
if ($Mode -eq 'Launch') {
    # One complete, verified backup before execution; never delete older saves.
    $backup = Join-Path $state.save_backups ($stamp + '-' + $Build)
    $bytes = (Get-ChildItem -LiteralPath $profile.data_dir -Recurse -File | Measure-Object Length -Sum).Sum
    if ((Get-PSDrive D).Free -lt ($bytes + 64MB)) { throw 'D: needs more room for a verified save backup.' }
    New-Item -ItemType Directory -Force -Path $backup | Out-Null
    $copy = Join-Path $backup 'data'
    Copy-Item -LiteralPath $profile.data_dir -Destination $copy -Recurse
    $separator = [IO.Path]::DirectorySeparatorChar
    $prefix = (Resolve-Path -LiteralPath $profile.data_dir).Path.TrimEnd([char[]]@($separator,[IO.Path]::AltDirectorySeparatorChar)) + $separator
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
$env:TEMP = $runtimeTemp
$env:TMP = $env:TEMP
$env:RUST_LOG = 'info'
if ($selected.config_path) { $env:VICTORY_CONFIG = $selected.config_path }
if ($selected.local_appdata) { $env:LOCALAPPDATA = $selected.local_appdata; New-Item -ItemType Directory -Force -Path $env:LOCALAPPDATA | Out-Null }
$log = Join-Path $runtimeRoot ($stamp + '-' + $Build + '-' + $Mode)
$arguments = @('run',('"' + $profile.game_executable + '"'),'--console',$profile.console)
if ($Mode -eq 'Launch') { $arguments += '--execute' }
if ($Mode -eq 'Launch') {
    $game = Start-Process -FilePath $selected.executable -ArgumentList $arguments -WorkingDirectory $env:VICTORY_GAME_DIR -RedirectStandardOutput "$log.stdout.log" -RedirectStandardError "$log.stderr.log" -PassThru -WindowStyle Normal
    $null = $game.Handle
} else {
    $info = [Diagnostics.ProcessStartInfo]::new()
    $info.FileName = $selected.executable; $info.Arguments = $arguments -join ' '; $info.WorkingDirectory = $env:VICTORY_GAME_DIR
    $info.UseShellExecute = $false; $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true; $info.RedirectStandardError = $true
    $game = [Diagnostics.Process]::new(); $game.StartInfo = $info
    [void]$game.Start()
    $outFile = [IO.File]::Open("$log.stdout.log",[IO.FileMode]::Create,[IO.FileAccess]::Write,[IO.FileShare]::Read)
    $errFile = [IO.File]::Open("$log.stderr.log",[IO.FileMode]::Create,[IO.FileAccess]::Write,[IO.FileShare]::Read)
    $out = $game.StandardOutput.BaseStream.CopyToAsync($outFile)
    $err = $game.StandardError.BaseStream.CopyToAsync($errFile)
    try { $game.WaitForExit(); $out.GetAwaiter().GetResult() | Out-Null; $err.GetAwaiter().GetResult() | Out-Null }
    finally { $outFile.Dispose(); $errFile.Dispose() }
}
$manifest.pid = $game.Id
$manifest.started_at = (Get-Date).ToString('o')
$manifest.stdout = "$log.stdout.log"
$manifest.stderr = "$log.stderr.log"
if ($Mode -eq 'Check') { $manifest.exit_code = $game.ExitCode }
$manifest | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath "$log.json" -Encoding UTF8
$manifest | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $runtimeRoot ('latest-' + $Mode.ToLowerInvariant() + '.json')) -Encoding UTF8
if ($Mode -eq 'Launch') { Write-Host "Started $Build. Save backup: $($manifest.save_backup)"; Write-Host "Logs: $log.stderr.log" }
else { $manifest | ConvertTo-Json -Depth 8 }
if ($Mode -eq 'Check' -and $game.ExitCode -ne 0) { throw "Import check failed: $($game.ExitCode). Read $log.stderr.log" }
