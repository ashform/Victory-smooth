param([string]$RepoPath='D:/GTA6-xbox')
$ErrorActionPreference='Stop'
$root='E:/GTA6-VIctory-Data/experiments/quality-foxhound-balanced-1440p-20261130'
if (Get-Process victory -ErrorAction SilentlyContinue) { throw 'Close the game normally before building.' }
$branch=(& git -C $RepoPath branch --show-current).Trim()
if ($branch -ne 'codex/quality-foxhound-balanced-1440p-20261130') { throw 'Select codex/quality-foxhound-balanced-1440p-20261130 before building this experiment.' }
if (@(& git -C $RepoPath status --porcelain).Count) { throw 'Commit or preserve source changes before creating a pinned build snapshot.' }
$revision=(& git -C $RepoPath rev-parse HEAD).Trim()
. 'E:/GTA6-VIctory-Data/experiments/quality-1440p-fullscreen-20261129/env.ps1'
$env:CARGO_PROFILE_RELEASE_LTO='false'
$env:CARGO_PROFILE_RELEASE_CODEGEN_UNITS='16'
$env:CARGO_BUILD_JOBS='2'
$env:CARGO_INCREMENTAL='0'
$env:TEMP='D:/GTA6-VIctory-Temp/quality-foxhound-balanced-1440p'
$env:TMP=$env:TEMP
New-Item -ItemType Directory -Force -Path $env:TEMP | Out-Null
Push-Location -LiteralPath $RepoPath
try {
    $ErrorActionPreference='Continue'
    & cargo --config profile.release.package.victory-loader.codegen-units=20 build --release --offline --locked -p victory *> (Join-Path $root 'compiler.log')
    $buildExit=$LASTEXITCODE
    $ErrorActionPreference='Stop'
    if ($buildExit -ne 0) { throw "Build failed ($buildExit). Read $root/compiler.log." }
} finally { Pop-Location }
if ((& git -C $RepoPath rev-parse HEAD).Trim() -ne $revision -or @(& git -C $RepoPath status --porcelain).Count) { throw 'Source changed during compilation; the snapshot was not promoted.' }
$snapshot=Join-Path 'D:/GTA6-VIctory-Builds' ('quality-foxhound-balanced-1440p-'+$revision.Substring(0,12)+'-'+(Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Path $snapshot | Out-Null
$exe=Join-Path $snapshot 'victory.exe'
Copy-Item -LiteralPath (Join-Path $env:CARGO_TARGET_DIR 'release/victory.exe') -Destination $exe
$pdb=Join-Path $env:CARGO_TARGET_DIR 'release/victory.pdb'
if (Test-Path -LiteralPath $pdb) { Copy-Item -LiteralPath $pdb -Destination (Join-Path $snapshot 'victory.pdb') }
$record=[ordered]@{
    branch=$branch;source_path=$RepoPath;source_revision=$revision
    runtime_tree=(& git -C $RepoPath rev-parse HEAD:crates).Trim();apps_tree=(& git -C $RepoPath rev-parse HEAD:apps).Trim()
    quality_base='c793e15fcac49e71cf6931051e470888f248642d';quality_port_base='bc948f9bc8040f97d8a2eac4662688af18b948ce';fsr_preset='balanced';output='2560x1440'
    upstream='https://github.com/readmet3xt-lab/foxhound';upstream_revision='7281175102a5c5347380e3fb550962dfe6b73986'
    executable=$exe;executable_sha256=(Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash
    built_at=[DateTimeOffset]::Now.ToString('o');profile='release';diagnostics=$false;lto=$false;codegen_units=16;loader_codegen_units=20
    loader_check_passed=$false;checks=@{};gameplay_tested=$false;baseline_unchanged=$true;shared_target=$env:CARGO_TARGET_DIR
    symbols_preserved=(Test-Path -LiteralPath (Join-Path $snapshot 'victory.pdb'))
}
$record | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $snapshot 'build.json') -Encoding UTF8
$record | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $root 'build.json') -Encoding UTF8
foreach ($file in Get-ChildItem -LiteralPath (Join-Path $root 'profiles') -Filter '*.json' -File) {
    $profile=Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json
    $profile | Add-Member -NotePropertyName source_revision -NotePropertyValue $revision -Force
    $profile | Add-Member -NotePropertyName executable -NotePropertyValue $exe -Force
    $profile | Add-Member -NotePropertyName executable_sha256 -NotePropertyValue $record.executable_sha256 -Force
    $profile | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $file.FullName -Encoding UTF8
}
[pscustomobject]$record | Select-Object branch,source_revision,executable,executable_sha256,built_at,symbols_preserved | ConvertTo-Json
