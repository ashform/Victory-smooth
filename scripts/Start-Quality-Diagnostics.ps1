param([string]$RepoPath='D:/GTA6-xbox',[string]$SessionPath)
$ErrorActionPreference='Stop'
if (@(Get-Process victory -ErrorAction SilentlyContinue).Count) { throw 'A game is already running. Close it normally before starting an isolated diagnostic.' }
if (-not $SessionPath) { $SessionPath='E:/GTA6-VIctory-Data/experiments/diagnosis-first-20261130/'+[DateTimeOffset]::UtcNow.ToString('yyyyMMdd-HHmmss') }
if (Test-Path -LiteralPath $SessionPath) { throw 'Use a new session folder; existing evidence is preserved.' }
$original='E:/GTA6-VIctory-Data/experiments/quality-1440p-fullscreen-20261129'
$profile=Get-Content -LiteralPath "$original/profile.json" -Raw | ConvertFrom-Json
$state=Get-Content -LiteralPath "$original/state.json" -Raw | ConvertFrom-Json
$build=Get-Content -LiteralPath "$original/build.json" -Raw | ConvertFrom-Json
if ($build.source_revision -ne 'c793e15fcac49e71cf6931051e470888f248642d' -or $build.executable_sha256 -ne '9060373B3E6C247744D566B511749D70EAEE3F5B79380C7EECBE863676A6BAE0') { throw 'Unexpected Quality executable identity.' }
if ((Get-FileHash -LiteralPath $build.executable -Algorithm SHA256).Hash -ne $build.executable_sha256) { throw 'Quality executable hash changed.' }
if (-not $build.loader_check_passed) { throw 'Preserved executable import verification is missing.' }
$verified=Get-Content -LiteralPath "$original/provider-verification.json" -Raw | ConvertFrom-Json
foreach ($file in $verified.files) { if ((Get-FileHash -LiteralPath $file.file -Algorithm SHA256).Hash.ToLowerInvariant() -ne $file.sha256) { throw 'FSR provider identity changed.' } }
if ((Get-PSDrive E).Free -lt 5GB) { throw 'Less than 5 GiB free on E:.' }
New-Item -ItemType Directory -Path $SessionPath | Out-Null
foreach ($dir in @('commands','runtime','temp')) { New-Item -ItemType Directory -Path (Join-Path $SessionPath $dir) | Out-Null }
$source=$profile.data_dir;$data=Join-Path $SessionPath 'data'
Copy-Item -LiteralPath $source -Destination $data -Recurse
$prefix=[IO.Path]::GetFullPath($source).TrimEnd('\')+'\'
$files=@(Get-ChildItem -LiteralPath $source -Recurse -File | ForEach-Object {
    $relative=$_.FullName.Substring($prefix.Length);$hash=(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
    if ((Get-FileHash -LiteralPath (Join-Path $data $relative) -Algorithm SHA256).Hash -ne $hash) { throw "Isolated save copy mismatch: $relative" }
    [ordered]@{path=$relative;bytes=$_.Length;sha256=$hash}
})
if (@(Get-ChildItem -LiteralPath $data -Recurse -File).Count -ne $files.Count) { throw 'Isolated data file count mismatch.' }
[ordered]@{source=$source;isolated_data=$data;files=$files;original_data_untouched=$true} | ConvertTo-Json -Depth 9 | Set-Content -LiteralPath (Join-Path $SessionPath 'preservation.json') -Encoding UTF8
$profile.data_dir=$data;$state.runtime_profile=Join-Path $SessionPath 'profile.json';$state.canonical_saves=$data;$state.local_runtime=Join-Path $SessionPath 'runtime';$state.runtime_temp=Join-Path $SessionPath 'temp'
$profile | ConvertTo-Json -Depth 14 | Set-Content -LiteralPath $state.runtime_profile -Encoding UTF8
$state | ConvertTo-Json -Depth 18 | Set-Content -LiteralPath (Join-Path $SessionPath 'state.json') -Encoding UTF8
$presentmon='E:/GTA6-VIctory-Tools/PresentMon-2.6.0/PresentMon-2.6.0-x64.exe'
$tag='VIctoryDiag-'+[Guid]::NewGuid().ToString('N').Substring(0,10)
$config=[ordered]@{id=(Split-Path -Leaf $SessionPath);presentmon=$presentmon;presentmon_sha256='B2A706BC6AD475749E3B7E3409263AA1E6906D45BDCF993F6DBC0F660188F1AF';presentmon_session=$tag;wpr_instance=$tag;wpr_profile='E:/GTA6-VIctory-Tools/diagnostics/GPU-bounded.wprp!GPU.Light';wpr_profile_sha256='C10C319BCF74782288A5232C543D4660E8BDCE5F23C75D0533A2367AD3D943AA';route_seconds=600;runtime_optimization_changes=$false;original_profile="$original/profile.json";source_revision=$build.source_revision;created_utc=[DateTimeOffset]::UtcNow.ToString('o')}
$config | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $SessionPath 'session.json') -Encoding UTF8
[ordered]@{session=$SessionPath;status='preparing';created_utc=$config.created_utc} | ConvertTo-Json | Set-Content -LiteralPath E:/GTA6-VIctory-Data/experiments/diagnosis-first-20261130/latest-session.json -Encoding UTF8
$recorder=Join-Path $PSScriptRoot 'Record-Gameplay.ps1'
$helper=Start-Process -FilePath powershell.exe -Verb RunAs -WindowStyle Hidden -PassThru -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-File',('"'+$recorder+'"'),'-SessionPath',('"'+$SessionPath+'"'))
$until=[DateTime]::UtcNow.AddSeconds(210)
while (-not (Test-Path -LiteralPath (Join-Path $SessionPath 'recorder-ready.json'))) {
    if (Test-Path -LiteralPath (Join-Path $SessionPath 'recorder-error.json')) { throw (Get-Content -LiteralPath (Join-Path $SessionPath 'recorder-error.json') -Raw) }
    $helper.Refresh();if ($helper.HasExited -or [DateTime]::UtcNow -gt $until) { throw 'Recorder did not become ready. The game was not launched.' }
    Start-Sleep -Milliseconds 300
}
# The game is launched by this non-elevated process using the unchanged Quality helper.
if ([Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Run the launcher as the normal user; only the recorder should be elevated.' }
& "$original/Play-FSR-1440p.ps1" -Build LatestBuild -Mode Launch -StatePath (Join-Path $SessionPath 'state.json') -BuildManifest "$original/build.json"
$launch=Get-Content -LiteralPath (Join-Path $state.local_runtime 'latest-launch.json') -Raw | ConvertFrom-Json
$launch | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $SessionPath 'launch.json') -Encoding UTF8
@{session=$SessionPath;pid=$launch.pid;status='launched_waiting_for_scene_and_Start_marker';executable=$launch.executable;executable_sha256=$launch.executable_sha256;source_revision=$launch.source_revision;isolated_saves=$data;backup=$launch.save_backup} | ConvertTo-Json -Depth 8
