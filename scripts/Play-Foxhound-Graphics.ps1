param([ValidateSet('Check','Shaders','Warm','Launch')][string]$Mode='Launch')
$ErrorActionPreference='Stop'
$root='E:/GTA6-VIctory-Data/experiments/foxhound-amd-graphics-20261130'
$profile=Get-Content -LiteralPath (Join-Path $root 'profile.json') -Raw | ConvertFrom-Json
$build=Get-Content -LiteralPath (Join-Path $root 'build.json') -Raw | ConvertFrom-Json
if ((Get-FileHash -LiteralPath $build.executable -Algorithm SHA256).Hash -ne $build.executable_sha256) { throw 'Foxhound executable identity changed.' }
if ($build.source_revision -ne '9fedc3feb6b9c0d84d2721f4a49f77dd0e090c27') { throw 'Unexpected Foxhound graphics source revision.' }
if (Get-Process victory -ErrorAction SilentlyContinue) { throw 'Another game or preparation tool is running. Let it finish or close the game normally.' }
if ($Mode -eq 'Launch' -and -not $build.loader_check_passed) { throw 'Foxhound import check has not passed.' }
if ([IO.Path]::GetFullPath($profile.data_dir) -ne [IO.Path]::GetFullPath((Join-Path $root 'data'))) { throw 'Refusing to use non-isolated saves.' }
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$record=[ordered]@{mode=$Mode;source_revision=$build.source_revision;executable=$build.executable;executable_sha256=$build.executable_sha256;settings=$profile.settings;console=$profile.console;data_dir=$profile.data_dir;cache_dir=$profile.cache_dir;game_executable=$profile.game_executable;baseline_unchanged=$true}
if ($Mode -eq 'Launch') {
    if ([Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Launch the game as the normal user.' }
    $backup=Join-Path 'D:/GTA6-VIctory-Backups/saves' ($stamp+'-FoxhoundGraphics')
    New-Item -ItemType Directory -Path $backup | Out-Null
    $copy=Join-Path $backup 'data'
    Copy-Item -LiteralPath $profile.data_dir -Destination $copy -Recurse
    $prefix=(Resolve-Path -LiteralPath $profile.data_dir).Path.TrimEnd('\')+'\'
    $files=@(Get-ChildItem -LiteralPath $profile.data_dir -Recurse -File | ForEach-Object {
        $rel=$_.FullName.Substring($prefix.Length);$hash=(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
        if ((Get-FileHash -LiteralPath (Join-Path $copy $rel) -Algorithm SHA256).Hash -ne $hash) { throw "Save backup verification failed: $rel" }
        [ordered]@{path=$rel;sha256=$hash;bytes=$_.Length}
    })
    if (@(Get-ChildItem -LiteralPath $copy -Recurse -File).Count -ne $files.Count) { throw 'Save backup count mismatch.' }
    [ordered]@{source=$profile.data_dir;backup=$copy;files=$files} | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath (Join-Path $backup 'backup.json') -Encoding UTF8
    $record['save_backup']=$copy
}
foreach($item in @(Get-ChildItem Env:VICTORY_*)) { Remove-Item -LiteralPath ('Env:'+$item.Name) }
foreach($setting in $profile.settings.PSObject.Properties) { Set-Item -LiteralPath ('Env:'+$setting.Name) -Value ([string]$setting.Value) }
$env:VICTORY_GAME_DIR=Split-Path -Parent $profile.game_executable
$env:VICTORY_DATA_DIR=$profile.data_dir;$env:VICTORY_CACHE_DIR=$profile.cache_dir
$env:VICTORY_CONFIG=Join-Path $root 'victory.toml'
$env:LOCALAPPDATA=Join-Path $root 'local-appdata'
$env:TEMP=Join-Path $root 'temp';$env:TMP=$env:TEMP;$env:RUST_LOG='info'
$argsText=switch($Mode) {
    'Check' { 'run "'+$profile.game_executable+'" --console '+$profile.console }
    'Launch' { 'run "'+$profile.game_executable+'" --console '+$profile.console+' --execute' }
    'Shaders' { 'shaders "'+$env:VICTORY_GAME_DIR+'"' }
    'Warm' { 'warm --used' }
}
$log=Join-Path $root ('runtime/'+$stamp+'-'+$Mode)
$info=[Diagnostics.ProcessStartInfo]::new()
$info.FileName=$build.executable;$info.Arguments=$argsText;$info.WorkingDirectory=$root
$info.UseShellExecute=$false;$info.CreateNoWindow=($Mode -ne 'Launch')
if ($Mode -eq 'Launch') {
    # Start-Process owns redirected file handles after this launcher returns.
    $process=Start-Process -FilePath $build.executable -ArgumentList $argsText -WorkingDirectory $root -WindowStyle Normal -PassThru -RedirectStandardOutput ($log+'.stdout.log') -RedirectStandardError ($log+'.stderr.log')
    $null=$process.Handle
} else {
    $info.RedirectStandardOutput=$true;$info.RedirectStandardError=$true
    $process=[Diagnostics.Process]::new();$process.StartInfo=$info
    [void]$process.Start()
    $outFile=[IO.File]::Open(($log+'.stdout.log'),[IO.FileMode]::Create,[IO.FileAccess]::Write,[IO.FileShare]::Read)
    $errFile=[IO.File]::Open(($log+'.stderr.log'),[IO.FileMode]::Create,[IO.FileAccess]::Write,[IO.FileShare]::Read)
    $out=$process.StandardOutput.BaseStream.CopyToAsync($outFile)
    $err=$process.StandardError.BaseStream.CopyToAsync($errFile)
    $record['pid']=$process.Id
    $record['started_at']=[DateTimeOffset]::Now.ToString('o')
    $record | ConvertTo-Json -Depth 9 | Set-Content -LiteralPath ($log+'.json') -Encoding UTF8
    try { $process.WaitForExit();$out.GetAwaiter().GetResult();$err.GetAwaiter().GetResult() }
    finally { $outFile.Dispose();$errFile.Dispose() }
    $record['exit_code']=$process.ExitCode
}
$record['pid']=$process.Id;$record['finished_or_launched_at']=[DateTimeOffset]::Now.ToString('o')
$record['stdout']=$log+'.stdout.log';$record['stderr']=$log+'.stderr.log'
$record | ConvertTo-Json -Depth 9 | Set-Content -LiteralPath ($log+'.json') -Encoding UTF8
$record | ConvertTo-Json -Depth 9 | Set-Content -LiteralPath (Join-Path $root ('latest-'+$Mode.ToLowerInvariant()+'.json')) -Encoding UTF8
if ($Mode -ne 'Launch' -and $record.exit_code -ne 0) { throw "Foxhound $Mode failed ($($record.exit_code)); read $log" }
if ($Mode -eq 'Check') {
    $build.loader_check_passed=$true
    $build | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $root 'build.json') -Encoding UTF8
    $build | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path (Split-Path -Parent $build.executable) 'build.json') -Encoding UTF8
}
$record | ConvertTo-Json -Depth 9
