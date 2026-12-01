param(
    [ValidateSet('Check','Launch','Plan')][string]$Mode='Launch',
    [ValidateSet('Ported','Conservative','Control')][string]$Preset='Conservative'
)
$ErrorActionPreference='Stop'
$root='E:/GTA6-VIctory-Data/experiments/quality-foxhound-stack-20261130'
$profilePath=Join-Path $root ('profiles/'+$Preset+'.json')
$profile=Get-Content -LiteralPath $profilePath -Raw | ConvertFrom-Json
$build=Get-Content -LiteralPath (Join-Path $root 'build.json') -Raw | ConvertFrom-Json
$profileHash=(Get-FileHash -LiteralPath $profilePath -Algorithm SHA256).Hash
$expectedData=@{Ported='data';Conservative='conservative-data';Control='control-data'}
if ([IO.Path]::GetFullPath($profile.data_dir) -ne [IO.Path]::GetFullPath((Join-Path $root $expectedData[$Preset]))) { throw 'Refusing non-isolated saves.' }
if ($build.branch -ne 'codex/port-foxhound-performance-20261130') { throw 'Unexpected port build identity.' }
if ((Get-FileHash -LiteralPath $build.executable -Algorithm SHA256).Hash -ne $build.executable_sha256) { throw 'Executable hash changed.' }
if ($profile.source_revision -ne $build.source_revision -or $profile.executable_sha256 -ne $build.executable_sha256) { throw 'Profile/build identities differ.' }
if ($profile.settings.VICTORY_FSR_4K -ne 'quality' -or $profile.settings.VICTORY_FSR_OUTPUT -ne '2560x1440' -or $profile.settings.VICTORY_FRAMEGEN -ne '0') { throw 'Expected preserved 1440p Quality without frame generation.' }
if ($Mode -eq 'Plan') {
    [ordered]@{preset=$Preset;source_revision=$build.source_revision;executable=$build.executable;data=$profile.data_dir;cache=$profile.cache_dir;settings=$profile.settings} | ConvertTo-Json -Depth 8
    return
}
if (Get-Process victory -ErrorAction SilentlyContinue) { throw 'Another game or preparation process is running. Close the game normally or let preparation finish.' }
foreach ($file in (Get-Content -LiteralPath (Join-Path $root 'provider-verification.json') -Raw | ConvertFrom-Json).files) {
    if ((Get-FileHash -LiteralPath $file.file -Algorithm SHA256).Hash.ToLowerInvariant() -ne $file.sha256.ToLowerInvariant()) { throw 'The preserved FSR provider identity changed.' }
}
if ($Mode -eq 'Launch') {
    if ([Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Launch as the normal user.' }
    $checked=$build.checks.PSObject.Properties[$Preset]
    if (-not $checked -or $checked.Value.profile_sha256 -ne $profileHash -or $checked.Value.executable_sha256 -ne $build.executable_sha256) {
        & $PSCommandPath -Mode Check -Preset $Preset | Out-Null
        $build=Get-Content -LiteralPath (Join-Path $root 'build.json') -Raw | ConvertFrom-Json
    }
}
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$record=[ordered]@{
    mode=$Mode;preset=$Preset;source_revision=$build.source_revision;executable=$build.executable
    executable_sha256=$build.executable_sha256;profile=$profilePath;profile_sha256=$profileHash
    settings=$profile.settings;console=$profile.console;data_dir=$profile.data_dir;cache_dir=$profile.cache_dir
    game_executable=$profile.game_executable;baseline_unchanged=$true
}
if ($Mode -eq 'Launch') {
    $backup=Join-Path 'D:/GTA6-VIctory-Backups/saves' ($stamp+'-QualityFoxhound-'+$Preset)
    New-Item -ItemType Directory -Path $backup | Out-Null
    $copy=Join-Path $backup 'data'
    Copy-Item -LiteralPath $profile.data_dir -Destination $copy -Recurse
    $separator=[IO.Path]::DirectorySeparatorChar
    $prefix=(Resolve-Path -LiteralPath $profile.data_dir).Path.TrimEnd([char[]]@($separator,[IO.Path]::AltDirectorySeparatorChar))+$separator
    $files=@(Get-ChildItem -LiteralPath $profile.data_dir -Recurse -File | ForEach-Object {
        $rel=$_.FullName.Substring($prefix.Length)
        $hash=(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
        if ((Get-FileHash -LiteralPath (Join-Path $copy $rel) -Algorithm SHA256).Hash -ne $hash) { throw "Save verification failed: $rel" }
        [ordered]@{path=$rel;sha256=$hash;bytes=$_.Length}
    })
    if ($files.Count -eq 0 -or @(Get-ChildItem -LiteralPath $copy -Recurse -File).Count -ne $files.Count) { throw 'Save backup count mismatch.' }
    [ordered]@{source=$profile.data_dir;backup=$copy;files=$files} | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath (Join-Path $backup 'backup.json') -Encoding UTF8
    $record['save_backup']=$copy
}
foreach ($item in @(Get-ChildItem Env:VICTORY_*)) { Remove-Item -LiteralPath ('Env:'+$item.Name) }
foreach ($setting in $profile.settings.PSObject.Properties) { Set-Item -LiteralPath ('Env:'+$setting.Name) -Value ([string]$setting.Value) }
$env:VICTORY_GAME_DIR=Split-Path -Parent $profile.game_executable
$env:VICTORY_DATA_DIR=$profile.data_dir
$env:VICTORY_CACHE_DIR=$profile.cache_dir
$env:VICTORY_CONFIG=Join-Path $root ('configs/'+$Preset+'.toml')
$env:LOCALAPPDATA=Join-Path $root ('local-appdata/'+$Preset)
$env:TEMP='D:/GTA6-VIctory-Temp/quality-foxhound-stack-runtime'
$env:TMP=$env:TEMP
$env:RUST_LOG='info'
New-Item -ItemType Directory -Force -Path $env:TEMP | Out-Null
$argsText='run "'+$profile.game_executable+'" --console '+$profile.console
if ($Mode -eq 'Launch') { $argsText+=' --execute' }
$log=Join-Path $root ('runtime/'+$stamp+'-'+$Preset+'-'+$Mode)
if ($Mode -eq 'Launch') {
    if (Get-Process victory -ErrorAction SilentlyContinue) { throw 'Another launch started; leave it running.' }
    $process=Start-Process -FilePath $build.executable -ArgumentList $argsText -WorkingDirectory $root -WindowStyle Normal -PassThru -RedirectStandardOutput ($log+'.stdout.log') -RedirectStandardError ($log+'.stderr.log')
    $null=$process.Handle
} else {
    $info=[Diagnostics.ProcessStartInfo]::new()
    $info.FileName=$build.executable;$info.Arguments=$argsText;$info.WorkingDirectory=$root
    $info.UseShellExecute=$false;$info.CreateNoWindow=$true
    $info.RedirectStandardOutput=$true;$info.RedirectStandardError=$true
    $process=[Diagnostics.Process]::new();$process.StartInfo=$info
    [void]$process.Start()
    $outFile=[IO.File]::Open(($log+'.stdout.log'),[IO.FileMode]::Create,[IO.FileAccess]::Write,[IO.FileShare]::Read)
    $errFile=[IO.File]::Open(($log+'.stderr.log'),[IO.FileMode]::Create,[IO.FileAccess]::Write,[IO.FileShare]::Read)
    $out=$process.StandardOutput.BaseStream.CopyToAsync($outFile)
    $err=$process.StandardError.BaseStream.CopyToAsync($errFile)
    try { $process.WaitForExit();$out.GetAwaiter().GetResult() | Out-Null;$err.GetAwaiter().GetResult() | Out-Null }
    finally { $outFile.Dispose();$errFile.Dispose() }
    $record['exit_code']=$process.ExitCode
}
$record['pid']=$process.Id
$record['finished_or_launched_at']=[DateTimeOffset]::Now.ToString('o')
$record['stdout']=$log+'.stdout.log';$record['stderr']=$log+'.stderr.log'
$record | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath ($log+'.json') -Encoding UTF8
$record | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $root ('latest-'+$Preset+'-'+$Mode.ToLowerInvariant()+'.json')) -Encoding UTF8
if ($Mode -eq 'Check') {
    if ($record.exit_code -ne 0) { throw "Import check failed ($($record.exit_code)); read $log.stderr.log." }
    $check=[ordered]@{profile_sha256=$profileHash;executable_sha256=$build.executable_sha256;manifest=$log+'.json'}
    $build.checks | Add-Member -NotePropertyName $Preset -NotePropertyValue $check -Force
    $build.loader_check_passed=$true
    $build | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $root 'build.json') -Encoding UTF8
}
[pscustomobject]$record | Select-Object mode,preset,source_revision,executable,pid,save_backup,exit_code,stderr | ConvertTo-Json
