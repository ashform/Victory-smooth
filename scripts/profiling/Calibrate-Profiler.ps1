param(
    [string]$SessionPath,
    [string]$ProfileManifest,
    [ValidateSet('baseline','presentmon','trace')][string[]]$Modes=@('baseline','presentmon','trace'),
    [int]$FixedIterations=0,
    [switch]$WithoutPresentMon
)
$ErrorActionPreference='Stop'
if(Get-Process victory -ErrorAction SilentlyContinue){throw 'The game must be closed normally: calibration needs an uncontended GPU.'}
$admin=[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if(-not $admin){throw 'Kernel ETW calibration requires an elevated recorder. This script never starts the game.'}
$tools='E:/GTA6-VIctory-Tools/diagnostics/profiler-fix-20261130'
if(-not $SessionPath){$SessionPath='E:/GTA6-VIctory-Data/experiments/profiler-proof-20261130/calibration-'+[DateTimeOffset]::UtcNow.ToString('yyyyMMdd-HHmmss')}
if(Test-Path -LiteralPath $SessionPath){throw 'Use a new calibration session; evidence is immutable.'}
New-Item -ItemType Directory -Path $SessionPath | Out-Null
$env:TEMP=Join-Path $SessionPath 'temp';$env:TMP=$env:TEMP
New-Item -ItemType Directory -Path $env:TEMP | Out-Null
if(-not $ProfileManifest){$ProfileManifest=Join-Path $tools 'profile-v1.json'}
$profile=Get-Content -LiteralPath $ProfileManifest -Raw | ConvertFrom-Json
if((Get-FileHash -LiteralPath $profile.path -Algorithm SHA256).Hash -ne $profile.sha256){throw 'Profile identity changed.'}
$pmExe='E:/GTA6-VIctory-Tools/PresentMon-2.6.0/PresentMon-2.6.0-x64.exe'
if((Get-FileHash -LiteralPath $pmExe -Algorithm SHA256).Hash -ne 'B2A706BC6AD475749E3B7E3409263AA1E6906D45BDCF993F6DBC0F660188F1AF'){throw 'PresentMon identity changed.'}
$wpr=Join-Path $env:SystemRoot 'System32/wpr.exe'
function Save($path,$value){[IO.File]::WriteAllText($path,($value|ConvertTo-Json -Depth 12),[Text.UTF8Encoding]::new($false))}
function Native([string]$exe,[string]$arguments,[string]$log){
    $info=[Diagnostics.ProcessStartInfo]::new();$info.FileName=$exe;$info.Arguments=$arguments;$info.UseShellExecute=$false;$info.CreateNoWindow=$true;$info.RedirectStandardOutput=$true;$info.RedirectStandardError=$true
    $child=[Diagnostics.Process]::new();$child.StartInfo=$info;[void]$child.Start()
    $o=$child.StandardOutput.ReadToEndAsync();$e=$child.StandardError.ReadToEndAsync()
    if(-not $child.WaitForExit(60000)){throw "Diagnostic command timed out; PID $($child.Id)."}
    $stdout=$o.GetAwaiter().GetResult();$stderr=$e.GetAwaiter().GetResult()
    [IO.File]::WriteAllText(($log+'.stdout.log'),$stdout);[IO.File]::WriteAllText(($log+'.stderr.log'),$stderr)
    $code=$child.ExitCode;$child.Dispose();return $code
}
if($FixedIterations -lt 0 -or $FixedIterations -gt 1048576){throw 'Invalid fixed workload size.'}
$results=@();$fixed=if($FixedIterations -gt 0){$FixedIterations}else{$null}
foreach($mode in $Modes){
    $dir=Join-Path $SessionPath $mode;New-Item -ItemType Directory -Path $dir | Out-Null
    $go=Join-Path $dir 'go';$tag='VIctoryDiag-'+[Guid]::NewGuid().ToString('N').Substring(0,12)
    $active=$false;$pm=$null;$probe=$null
    $record=[ordered]@{mode=$mode;session=$tag;started_utc=[DateTimeOffset]::UtcNow.ToString('o');profile=$profile;scope='Synthetic calibration,not gameplay';fixed_iterations=$fixed;live_presentmon=($mode -ne 'baseline' -and -not $WithoutPresentMon)}
    try {
        $argsList=@(('"'+$dir+'"'),('"'+$go+'"'));if($null -ne $fixed){$argsList+=[string]$fixed}
        # Capture process/thread/provider bootstrap, not only workload events.
        # A late recorder can have raw GPU events without usable attribution.
        if($mode -eq 'trace'){
            $code=Native $wpr ('-start "'+$profile.profile+'" -filemode -recordtempto "'+$env:TEMP+'" -instancename '+$tag) (Join-Path $dir 'wpr-start')
            if($code -ne 0){throw "Named WPR start failed ($code)."};$active=$true
            $record['trace_started_before_process']=$true
        }
        $probe=Start-Process -FilePath (Join-Path $tools 'Profiler-Probe.exe') -ArgumentList $argsList -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $dir 'probe.stdout.log') -RedirectStandardError (Join-Path $dir 'probe.stderr.log')
        $null=$probe.Handle
        $readyUntil=[DateTime]::UtcNow.AddSeconds(10)
        while(-not(Test-Path -LiteralPath (Join-Path $dir 'ready.txt'))){if($probe.HasExited -or [DateTime]::UtcNow -gt $readyUntil){throw 'Calibration probe did not become ready.'};Start-Sleep -Milliseconds 100;$probe.Refresh()}
        $record['pid']=$probe.Id
        if($mode -ne 'baseline' -and -not $WithoutPresentMon){
            $pm=Start-Process -FilePath $pmExe -ArgumentList @('--process_id',$probe.Id,'--session_name',$tag,'--timed','30','--terminate_after_timed','--terminate_on_proc_exit','--no_console_stats','--no_track_input','--qpc_time','--v2_metrics','--output_file',(Join-Path $dir 'frames.csv')) -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $dir 'presentmon.stdout.log') -RedirectStandardError (Join-Path $dir 'presentmon.stderr.log')
            $null=$pm.Handle;Start-Sleep -Milliseconds 600;$pm.Refresh();if($pm.HasExited){throw 'PresentMon exited before the probe started.'}
        }
        Save (Join-Path $dir 'capture.json') $record
        [IO.File]::WriteAllText($go,'go')
        $deadline=[Diagnostics.Stopwatch]::StartNew()
        while(-not $probe.HasExited){
            if($deadline.Elapsed.TotalSeconds -gt 25){throw 'Probe exceeded its bounded calibration duration; capture is invalid.'}
            $bytes=(Get-ChildItem -LiteralPath $SessionPath -Recurse -File | Measure-Object Length -Sum).Sum
            if($bytes -gt 1GB -or (Get-PSDrive E).Free -lt 3GB){throw 'Calibration storage guard reached.'}
            Start-Sleep -Milliseconds 200;$probe.Refresh()
        }
        [void]$probe.WaitForExit(1000);$record['probe_exit_code']=$probe.ExitCode
        if($probe.ExitCode -ne 0){throw "Probe failed ($($probe.ExitCode)); inspect stderr."}
        $end=Get-Content -LiteralPath (Join-Path $dir 'end.json') -Raw | ConvertFrom-Json
        if(-not $end.completed){throw 'Probe was interrupted.'};if($null -eq $fixed){$fixed=$end.gpu_iterations}
    } catch { $record['error']=$_.Exception.Message;throw }
    finally {
        if($active){$code=Native $wpr ('-stop "'+(Join-Path $dir 'trace.etl')+'" -instancename '+$tag) (Join-Path $dir 'wpr-stop');$record['wpr_stop_exit_code']=$code;if($code -eq 0){$active=$false}}
        if($null -ne $pm){$pm.Refresh();if(-not $pm.HasExited){$record['pm_stop_exit_code']=Native $pmExe ('--session_name '+$tag+' --terminate_existing_session') (Join-Path $dir 'presentmon-stop')};$record['pm_exited']=$pm.WaitForExit(10000)}
        $record['finished_utc']=[DateTimeOffset]::UtcNow.ToString('o');$record['wpr_cleanup_pending']=$active
        Save (Join-Path $dir 'capture.json') $record
    }
    $results+=$record
}
Save (Join-Path $SessionPath 'capture-results.json') @{runs=$results;fixed_iterations=$fixed;validation='Captured,not yet accepted;compare truth,ETW and livePresentMon before claims.';game_was_not_started=$true}
Save 'E:/GTA6-VIctory-Data/experiments/profiler-proof-20261130/latest-calibration.json' @{session=$SessionPath;status='captured_needs_validation'}
$SessionPath
