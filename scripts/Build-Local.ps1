param([string]$SourcePath = 'D:/GTA6-xbox', [switch]$Plan, [ValidateSet('Release','Diagnostics')][string]$Profile = 'Release', [string]$RuntimeManifest)
$ErrorActionPreference = 'Stop'
$SourcePath = (Resolve-Path -LiteralPath $SourcePath).Path
if (-not (Test-Path -LiteralPath (Join-Path $SourcePath 'Cargo.toml'))) { throw 'Choose an existing VIctory source checkout.' }
$branch = (& git -C $SourcePath branch --show-current).Trim()
$revision = (& git -C $SourcePath rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0) { throw 'Cannot read the source commit.' }
$sharedRepository = (& git -C $SourcePath rev-parse --path-format=absolute --git-common-dir).Trim()
$projectRepository = (& git -C 'D:/GTA6-xbox' rev-parse --path-format=absolute --git-common-dir).Trim()
if ($sharedRepository -ne $projectRepository) { throw 'Choose a branch/worktree of this project. A different fork needs its own source review and build setup.' }
$target = 'D:/GTA6-xbox/target/refresh-summary-build'
$temp = 'D:/GTA6-VIctory-Temp/manual-build'
$rootsFile = 'D:/GTA6-VIctory-Builds/compiler-roots.json'
$roots = @(
    [pscustomobject]@{path='D:\GTA6-xbox'; units=14},
    [pscustomobject]@{path='E:\GTA6-VIctory-Data\worktrees\texture-streaming'; units=15}
)
if (Test-Path -LiteralPath $rootsFile) { $roots = @(Get-Content -LiteralPath $rootsFile -Raw | ConvertFrom-Json) }
$rootConfig = $roots | Where-Object path -EQ $SourcePath | Select-Object -First 1
if (-not $rootConfig) {
    $next = [int](($roots | Measure-Object units -Maximum).Maximum) + 1
    if ($next -gt 256) { throw 'The compiler-root map is full. Choose a fresh compiler cache before adding another checkout.' }
    $rootConfig = [pscustomobject]@{path=$SourcePath; units=$next}
    $roots += $rootConfig
}
# Keep the changed loader's cached env!(CARGO_MANIFEST_DIR) tied to its
# source checkout while sharing the other compiler output safely.
$cargoProfile = if ($Profile -eq 'Diagnostics') { 'diag' } else { 'release' }
$loaderUnits = if ($cargoProfile -eq 'release') { if ($SourcePath -eq 'D:\GTA6-xbox') { 20 } else { [int]$rootConfig.units + 6 } } else { [int]$rootConfig.units }
if ($loaderUnits -gt 256) { throw 'The compiler-root map needs a fresh slot for this release checkout.' }
$arguments = @('--config',("profile.$cargoProfile.package.victory-loader.codegen-units=" + $loaderUnits),'build','--profile',$cargoProfile,'--offline','--locked','-p','victory')
if ($Profile -eq 'Diagnostics') { $arguments += @('--features','diagnostics') }
$statePath = Join-Path $PSScriptRoot 'project-state.json'
if (-not (Test-Path -LiteralPath $statePath)) { $statePath = Join-Path $SourcePath 'docs/project-state.json' }
$buildState = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
$runtime = if ($branch -eq 'main' -and $buildState.builds.main.runtime_profile) { $buildState.builds.main } else { $buildState }
if ($branch -ne 'main') {
    $branchRuntime = $buildState.builds.PSObject.Properties | ForEach-Object Value | Where-Object { $_.branch -eq $branch -and $_.runtime_profile } | Select-Object -First 1
    if ($branchRuntime) { $runtime = $branchRuntime }
}
if ($RuntimeManifest) { $runtime = Get-Content -LiteralPath $RuntimeManifest -Raw | ConvertFrom-Json }
$runtimeProfile = if ($runtime.runtime_profile) { $runtime.runtime_profile } else { $buildState.runtime_profile }
$runtimeSettings = Get-Content -LiteralPath $runtimeProfile -Raw | ConvertFrom-Json
if ($Plan) { [ordered]@{source=$SourcePath; branch=$branch; commit=$revision; target=$target; temp=$temp; cargo_arguments=$arguments; runtime_profile=$runtimeProfile; data_dir=$runtimeSettings.data_dir; requires_game_closed=$true; tools='E:/GTA6-VIctory-Tools'; snapshots='D:/GTA6-VIctory-Builds'} | ConvertTo-Json -Depth 6; return }
if (@(Get-Process victory -ErrorAction SilentlyContinue).Count) { throw 'Save and close the game normally before compiling; this PC needs the RAM.' }
if (@(& git -C $SourcePath status --porcelain --untracked-files=no).Count) { throw 'Commit or stash tracked source edits before building, so the executable has an exact rollback commit.' }
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $rootsFile) | Out-Null
ConvertTo-Json -InputObject @($roots) -Depth 4 | Set-Content -LiteralPath $rootsFile -Encoding UTF8
$tools = 'E:/GTA6-VIctory-Tools'
$env:CARGO_HOME = Join-Path $tools 'cargo'
$env:RUSTUP_HOME = Join-Path $tools 'rustup'
$env:RUSTUP_AUTO_INSTALL = '0'
$env:CARGO_NET_OFFLINE = 'true'
$env:Path = (Join-Path $env:CARGO_HOME 'bin') + ';' + $env:Path
$linker = Get-ChildItem -Path "$tools/MSVC/VC/Tools/MSVC/*/bin/Hostx64/x64/link.exe" | Sort-Object FullName -Descending | Select-Object -First 1
if (-not $linker) { throw 'The existing E: MSVC tools were not found.' }
$env:CARGO_TARGET_X86_64_PC_WINDOWS_MSVC_LINKER = $linker.FullName
$env:CARGO_TARGET_DIR = $target
$env:CARGO_BUILD_JOBS = '2'
$env:CARGO_INCREMENTAL = '0'
$env:CARGO_PROFILE_DEV_DEBUG = '0'
$env:CARGO_PROFILE_TEST_DEBUG = '0'
$env:CARGO_PROFILE_DIAG_LTO = 'false'
$env:CARGO_PROFILE_DIAG_CODEGEN_UNITS = '16'
$env:CARGO_PROFILE_RELEASE_LTO = 'false'
$env:CARGO_PROFILE_RELEASE_CODEGEN_UNITS = '16'
$env:RUSTFLAGS = ' '
Remove-Item Env:CARGO_ENCODED_RUSTFLAGS -ErrorAction SilentlyContinue
foreach ($item in @(Get-ChildItem Env:VICTORY_*)) { Remove-Item -LiteralPath "Env:$($item.Name)" }
$env:TEMP = $temp; $env:TMP = $temp
New-Item -ItemType Directory -Force -Path $temp | Out-Null
Push-Location -LiteralPath $SourcePath
try {
    # Windows PowerShell writes native progress messages to its error stream.
    # Let cargo finish, then decide using its exit code.
    $savedPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try { & cargo @arguments; $code = $LASTEXITCODE } finally { $ErrorActionPreference = $savedPreference }
    if ($code -ne 0) { throw "Build failed ($code). The previous executables are preserved." }
} finally { Pop-Location }
if ((& git -C $SourcePath rev-parse HEAD).Trim() -ne $revision -or @(& git -C $SourcePath status --porcelain --untracked-files=no).Count) { throw 'Source changed during compilation; the build is not published.' }
$safeBranch = if ($branch) { $branch -replace '[^a-zA-Z0-9._-]','-' } else { 'detached' }
$snapshot = Join-Path 'D:/GTA6-VIctory-Builds' ($safeBranch + '-' + $revision.Substring(0,12) + '-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Force -Path $snapshot | Out-Null
$exe = Join-Path $snapshot 'victory.exe'
Copy-Item -LiteralPath (Join-Path $target ($cargoProfile + '/victory.exe')) -Destination $exe
$pdb = Join-Path $target ($cargoProfile + '/victory.pdb')
if (Test-Path -LiteralPath $pdb) { Copy-Item -LiteralPath $pdb -Destination (Join-Path $snapshot 'victory.pdb') }
$record = [ordered]@{branch=$branch; source_path=$SourcePath; source_revision=$revision; runtime_tree=(& git -C $SourcePath rev-parse HEAD:crates).Trim(); apps_tree=(& git -C $SourcePath rev-parse HEAD:apps).Trim(); executable=$exe; executable_sha256=(Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash; built_at=(Get-Date).ToString('o'); loader_check_passed=$false; gameplay_tested=$false; profile=$cargoProfile; diagnostics=($Profile -eq 'Diagnostics'); lto=$false; codegen_units=16; loader_codegen_units=$loaderUnits; runtime_profile=$runtimeProfile; data_dir=$runtimeSettings.data_dir; local_runtime=$runtime.local_runtime; runtime_temp=$runtime.runtime_temp; provider_verification=$runtime.provider_verification; config_path=$runtime.config_path; local_appdata=$runtime.local_appdata; requires_fsr_quality=[bool]$runtime.requires_fsr_quality; symbols_preserved=(Test-Path -LiteralPath (Join-Path $snapshot 'victory.pdb'))}
$record.supports_fsr_menu = [bool]$runtime.supports_fsr_menu
$record | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $snapshot 'build.json') -Encoding UTF8
$latest = 'D:/GTA6-VIctory-Builds/latest-build.json'
$play = Join-Path $PSScriptRoot 'Play-Local.ps1'
try {
    & $play -Build LatestBuild -Mode Check -BuildManifest (Join-Path $snapshot 'build.json')
    $record.loader_check_passed = $true
} catch {
    $record.loader_check_passed = $false
    $record | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $snapshot 'build.json') -Encoding UTF8
    throw
}
$record | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $snapshot 'build.json') -Encoding UTF8
if (Test-Path -LiteralPath $latest) { Copy-Item -LiteralPath $latest -Destination (Join-Path $snapshot 'previous-latest-build.json') }
$record | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $latest -Encoding UTF8
$updater = Join-Path $PSScriptRoot 'Update-Project-Guide.ps1'
if (Test-Path -LiteralPath $updater) { & $updater -RepoPath $SourcePath }
Write-Host "Built $branch at $revision"
Write-Host "Executable: $exe"
Write-Host "Start it with: powershell.exe -NoProfile -ExecutionPolicy Bypass -File E:\GTA6-VIctory-Data\launchers\Play-Local.ps1 -Build LatestBuild"
