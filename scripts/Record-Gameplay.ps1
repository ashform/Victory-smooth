param([Parameter(Mandatory)][string]$SessionPath)
$ErrorActionPreference='Stop'
$config=Get-Content -LiteralPath (Join-Path $SessionPath 'session.json') -Raw | ConvertFrom-Json
$env:TEMP=Join-Path $SessionPath 'temp'; $env:TMP=$env:TEMP
New-Item -ItemType Directory -Force -Path $env:TEMP | Out-Null
$clock=[Diagnostics.Stopwatch]::StartNew()
$frequency=[Diagnostics.Stopwatch]::Frequency
$wpr=Join-Path $env:SystemRoot 'system32/wpr.exe'
$ownedWpr=$false; $burstEnd=0.0; $burstCount=0; $burstFile=$null
$routeStart=$null; $scene='loading-or-unlabelled'; $stop=$false; $reason='maximum recorder duration'
$pm=$null; $samples=0; $lastSample=-10.0; $previousCpu=$null; $previousCpuQpc=$null
$routeSeconds=if($config.route_seconds){[int]$config.route_seconds}else{600}
$maximumSeconds=if($config.maximum_seconds){[int]$config.maximum_seconds}else{1800}
if($routeSeconds -lt 15 -or $routeSeconds -gt 600 -or $maximumSeconds -lt $routeSeconds -or $maximumSeconds -gt 1800){throw 'Invalid bounded recorder duration.'}
$done=[Collections.Generic.HashSet[string]]::new()
function Save-Json($Name,$Value) {
    [IO.File]::WriteAllText((Join-Path $SessionPath $Name),($Value | ConvertTo-Json -Depth 12),[Text.UTF8Encoding]::new($false))
}
function Event($Kind,$Note,$Extra) {
    $row=[ordered]@{utc=[DateTimeOffset]::UtcNow.ToString('o');qpc=[Diagnostics.Stopwatch]::GetTimestamp();qpc_frequency=$frequency;kind=$Kind;scene=$scene;note=$Note;detail=$Extra}
    [IO.File]::AppendAllText((Join-Path $SessionPath 'events.jsonl'),(($row | ConvertTo-Json -Depth 10 -Compress)+[Environment]::NewLine),[Text.UTF8Encoding]::new($false))
}
function End-Burst {
    if (-not $script:ownedWpr) { return }
    $output=@(& $wpr -stop $script:burstFile -instancename $config.wpr_instance 2>&1)
    $code=$LASTEXITCODE
    Event 'trace_end' 'Owned bounded WPR capture stopped; this interval is diagnostic, not baseline.' @{exit_code=$code;file=$script:burstFile;output=($output -join "`n")}
    if ($code -ne 0) { throw "Owned WPR stop failed ($code); inspect the named instance before retrying." }
    $script:ownedWpr=$false
}
function Stop-OwnedPresentMon([string]$Executable,[string]$SessionName) {
    if ($SessionName -notmatch '^VIctoryDiag-[a-f0-9]+$') { throw 'Refusing to stop an unowned PresentMon session.' }
    # Windows PowerShell treats native stderr as a terminating error under Stop.
    # PresentMon prints normal shutdown messages there; capture both pipes directly.
    $info=[Diagnostics.ProcessStartInfo]::new()
    $info.FileName=$Executable
    $info.Arguments="--session_name $SessionName --terminate_existing_session"
    $info.UseShellExecute=$false;$info.CreateNoWindow=$true
    $info.RedirectStandardOutput=$true;$info.RedirectStandardError=$true
    $child=[Diagnostics.Process]::new();$child.StartInfo=$info
    try {
        [void]$child.Start()
        $stdout=$child.StandardOutput.ReadToEndAsync();$stderr=$child.StandardError.ReadToEndAsync()
        if (-not $child.WaitForExit(10000)) { throw "Owned PresentMon stop helper timed out (PID $($child.Id))." }
        return @{exit_code=$child.ExitCode;stdout=$stdout.GetAwaiter().GetResult();stderr=$stderr.GetAwaiter().GetResult()}
    } finally { $child.Dispose() }
}
try {
    $admin=[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $admin) { throw 'The recorder needs Windows administrator approval for ETW. The game must remain non-elevated.' }
    if($config.wpr_instance -notmatch '^VIctoryDiag-[a-f0-9]+$' -or $config.presentmon_session -notmatch '^VIctoryDiag-[a-f0-9]+$'){throw "Only this recorder's named sessions may be controlled."}
    if ((Get-FileHash -LiteralPath $config.presentmon -Algorithm SHA256).Hash -ne $config.presentmon_sha256) { throw 'PresentMon identity changed.' }
    $traceFile=($config.wpr_profile -split '!',2)[0]
    if ((Get-FileHash -LiteralPath $traceFile -Algorithm SHA256).Hash -ne $config.wpr_profile_sha256) { throw 'Bounded trace profile identity changed.' }
    if(-not $config.skip_selftest){
    # A short isolated self-test validates ETW permissions/profile syntax before game launch.
    $testName=$config.presentmon_session+'-self'
    $selfInfo=[Diagnostics.ProcessStartInfo]::new()
    $selfInfo.FileName=$config.presentmon
    $selfInfo.Arguments="--process_id $PID --session_name $testName --timed 2 --terminate_after_timed --no_console_stats --no_track_input --no_track_gpu --qpc_time --no_csv"
    $selfInfo.UseShellExecute=$false;$selfInfo.CreateNoWindow=$true
    $selfInfo.RedirectStandardOutput=$true;$selfInfo.RedirectStandardError=$true
    $self=[Diagnostics.Process]::new();$self.StartInfo=$selfInfo
    [void]$self.Start()
    if (-not $self.WaitForExit(15000)) { throw 'PresentMon ETW self-test timed out.' }
    [IO.File]::WriteAllText((Join-Path $SessionPath 'selftest-presentmon.stdout.log'),$self.StandardOutput.ReadToEnd())
    [IO.File]::WriteAllText((Join-Path $SessionPath 'selftest-presentmon.stderr.log'),$self.StandardError.ReadToEnd())
    if ($self.ExitCode -ne 0) { throw "PresentMon ETW self-test returned $($self.ExitCode)." }
    $startArgs=@('-start',$config.wpr_profile,'-recordtempto',$env:TEMP,'-instancename',$config.wpr_instance)
    if($config.wpr_filemode){$startArgs+='-filemode'}
    $output=@(& $wpr @startArgs 2>&1)
    if ($LASTEXITCODE -ne 0) { throw ('WPR profile self-test failed: '+($output -join ' ')) }
    $ownedWpr=$true; $burstFile=Join-Path $SessionPath 'selftest-cpu-gpu.etl'
    Start-Sleep -Seconds 1
    End-Burst
    }
    Save-Json 'recorder-ready.json' @{status='ready_waiting_for_launch';admin=$admin;recorder_pid=$PID;utc=[DateTimeOffset]::UtcNow.ToString('o');qpc_frequency=$frequency;selftest='ETW only; not a gameplay sample'}
    while (-not (Test-Path -LiteralPath (Join-Path $SessionPath 'launch.json'))) {
        if ($clock.Elapsed.TotalSeconds -gt 240) { throw 'Timed out waiting for the normal game launch.' }
        Start-Sleep -Milliseconds 250
    }
    $launch=Get-Content -LiteralPath (Join-Path $SessionPath 'launch.json') -Raw | ConvertFrom-Json
    $game=Get-Process -Id $launch.pid -ErrorAction Stop
    if ([IO.Path]::GetFullPath($game.Path) -ne [IO.Path]::GetFullPath($launch.executable)) { throw 'Launch PID/executable mismatch.' }
    if ((Get-FileHash -LiteralPath $game.Path -Algorithm SHA256).Hash -ne $launch.executable_sha256) { throw 'Game executable identity mismatch.' }
    Save-Json 'capture.json' @{pid=$game.Id;process_started_utc=$game.StartTime.ToUniversalTime().ToString('o');executable=$game.Path;executable_sha256=$launch.executable_sha256;settings=$launch.settings;console=$launch.console;qpc=[Diagnostics.Stopwatch]::GetTimestamp();qpc_frequency=$frequency;route_seconds=$routeSeconds;sampling_seconds=5;gpu_metrics_enabled=[bool]$config.track_gpu;light_metrics=[bool]$config.light_metrics;limitations=@('External observer overhead unquantified until controlled windows.','Presentation timestamps are not simulation-frame completion.','GPUBusy calibrated on a simple probe; complex game attribution needs coverage checks. CPUBusy is a wall span, not scheduled CPU time; GPUTime includes waits.','Saved GPU packet reconstruction is unsupported; zero packets are unavailable data.','GPU engine counters overlap; shared memory is not proof of spill.','Light mode omits PDH paging/engine counters; copy counters are not PCIe traffic.','WPR burst windows are intrusive and must be excluded from normal baseline.','Scene and visual/audio labels are user reports; chat receipt may follow onset.')}
    $presentArgs=@('--process_id',$game.Id,'--session_name',$config.presentmon_session,'--timed',[string]$maximumSeconds,'--terminate_after_timed','--terminate_on_proc_exit','--no_console_stats','--no_track_input','--qpc_time','--output_file',(Join-Path $SessionPath 'frames.csv'))
    if($config.track_gpu){$presentArgs+='--v2_metrics'}else{$presentArgs+='--no_track_gpu'}
    $pm=Start-Process -FilePath $config.presentmon -WindowStyle Hidden -PassThru -ArgumentList $presentArgs -RedirectStandardOutput (Join-Path $SessionPath 'presentmon.stdout.log') -RedirectStandardError (Join-Path $SessionPath 'presentmon.stderr.log')
    $null=$pm.Handle
    Event 'attached' 'Recorder attached to exact Quality executable; route clock waits for Start marker.' @{game_pid=$game.Id;presentmon_pid=$pm.Id}
    $counterPaths=@('\Memory\Available MBytes','\Memory\Committed Bytes','\Memory\Commit Limit','\Memory\Pages Input/sec','\Memory\Page Reads/sec','\Memory\Pages Output/sec','\Processor(_Total)\% Processor Time','\PhysicalDisk(_Total)\Disk Read Bytes/sec','\PhysicalDisk(_Total)\Avg. Disk sec/Read')
    $discovery=if(-not $config.light_metrics){Get-Counter -Counter '\GPU Engine(*)\Utilization Percentage','\GPU Process Memory(*)\Dedicated Usage','\GPU Process Memory(*)\Shared Usage' -ErrorAction SilentlyContinue}else{$null}
    $counterPaths+=@($discovery.CounterSamples | Where-Object { $_.InstanceName -match "pid_$($game.Id)_" -and ($_.Path -match 'gpu process memory' -or $_.InstanceName -match 'engtype_(3d|copy|compute)') } | Select-Object -ExpandProperty Path)
    while (-not $stop -and $clock.Elapsed.TotalSeconds -lt $maximumSeconds) {
        $game.Refresh(); if ($game.HasExited) { $reason='game exited normally or crashed; inspect logs'; break }
        foreach ($file in @(Get-ChildItem -LiteralPath (Join-Path $SessionPath 'commands') -Filter '*.json' | Sort-Object Name)) {
            if (-not $done.Add($file.Name)) { continue }
            $command=Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json
            if ($command.scene) { $scene=[string]$command.scene }
            Event 'marker' $command.note $command
            switch ($command.kind) {
                'Start' { if ($null -eq $routeStart) { $routeStart=[long]$command.qpc; Event 'route_start' 'Bounded gameplay window started.' @{seconds=$routeSeconds} } }
                'Stop' { $stop=$true; $reason='recorder stop requested; game left running' }
                'Burst' {
                    if ($ownedWpr -or $burstCount -ge 3) { Event 'trace_refused' 'At most three separate bounded bursts; no overlapping capture.' $null; break }
                    $burstCount++; $burstFile=Join-Path $SessionPath ('burst-'+$burstCount+'.etl')
                    $startArgs=@('-start',$config.wpr_profile,'-recordtempto',$env:TEMP,'-instancename',$config.wpr_instance)
                    if($config.wpr_filemode){$startArgs+='-filemode'}
                    $output=@(& $wpr @startArgs 2>&1)
                    $code=$LASTEXITCODE
                    Event 'trace_start' 'Requested bounded CPU/GPU scheduling trace.' @{exit_code=$code;file=$burstFile;seconds=[Math]::Min(20,[Math]::Max(2,$command.duration_seconds));output=($output -join "`n")}
                    if ($code -eq 0) { $ownedWpr=$true; $burstEnd=$clock.Elapsed.TotalSeconds+[Math]::Min(20,[Math]::Max(2,$command.duration_seconds)) }
                }
            }
        }
        if ($ownedWpr -and $clock.Elapsed.TotalSeconds -ge $burstEnd) { End-Burst }
        $routeElapsed=if ($null -eq $routeStart) { $null } else { ([Diagnostics.Stopwatch]::GetTimestamp()-$routeStart)/$frequency }
        if ($null -ne $routeElapsed -and $routeElapsed -ge $routeSeconds) { $reason='bounded route complete; game left running'; break }
        if ($clock.Elapsed.TotalSeconds-$lastSample -ge 5) {
            $lastSample=$clock.Elapsed.TotalSeconds
            $t0=[Diagnostics.Stopwatch]::GetTimestamp();$cpu=$game.TotalProcessorTime.TotalSeconds
            $busy=if ($null -ne $previousCpuQpc -and $t0 -gt $previousCpuQpc) { ($cpu-$previousCpu)/(($t0-$previousCpuQpc)/$frequency) } else { $null }
            $errors=@();$set=if(-not $config.light_metrics){Get-Counter -Counter $counterPaths -ErrorAction SilentlyContinue -ErrorVariable errors}else{$null}
            $values=[ordered]@{};foreach ($v in $set.CounterSamples) { if ($v.Status -eq 0) { $values[$v.Path]=$v.CookedValue } }
            $invalidCounters=if ($config.light_metrics) { 0 } else { @($set.CounterSamples | Where-Object { $null -ne $_ -and $_.Status -ne 0 }).Count }
            $row=[ordered]@{utc=[DateTimeOffset]::UtcNow.ToString('o');qpc=$t0;qpc_end=[Diagnostics.Stopwatch]::GetTimestamp();route_elapsed_seconds=$routeElapsed;scene=$scene;title=$game.MainWindowTitle;private_bytes=$game.PrivateMemorySize64;working_set_bytes=$game.WorkingSet64;cpu_total_seconds=$cpu;cpu_cores_busy=$busy;cpu_percent_machine=$(if ($null -ne $busy) { 100*$busy/[Environment]::ProcessorCount } else { $null });wpr_active=$ownedWpr;counters=$values;counter_errors=@($errors | ForEach-Object {$_.Exception.Message});invalid_counter_count=$invalidCounters}
            [IO.File]::AppendAllText((Join-Path $SessionPath 'samples.jsonl'),(($row | ConvertTo-Json -Depth 8 -Compress)+[Environment]::NewLine),[Text.UTF8Encoding]::new($false))
            $samples++;$previousCpu=$cpu;$previousCpuQpc=$t0
            $pm.Refresh()
            Save-Json 'status.json' @{status='recording';pid=$game.Id;recorder_pid=$PID;route_elapsed_seconds=$routeElapsed;scene=$scene;sample_count=$samples;presentmon_running=(-not $pm.HasExited);wpr_active=$ownedWpr;utc=$row.utc;last_sample=$row}
            $bytes=(Get-ChildItem -LiteralPath $SessionPath -Recurse -File | Measure-Object Length -Sum).Sum
            if ((Get-PSDrive E).Free -lt 3GB -or $bytes -gt 2GB) { $reason='recorder storage guard reached; game left running'; break }
        }
        Start-Sleep -Milliseconds 200
    }
} catch {
    $reason=$_.Exception.Message
    Save-Json 'recorder-error.json' @{error=$reason;utc=[DateTimeOffset]::UtcNow.ToString('o');stack=$_.ScriptStackTrace}
} finally {
    $cleanupErrors=@()
    try { if ($ownedWpr) { End-Burst } } catch { $cleanupErrors+=$_.Exception.Message }
    try {
        if ($null -ne $pm) {
            $output=Stop-OwnedPresentMon $config.presentmon $config.presentmon_session
            Event 'presentmon_stop' 'Only this session was stopped; game process untouched.' $output
            if ($output.exit_code -ne 0) { $cleanupErrors+="Owned PresentMon stop returned $($output.exit_code)." }
            if (-not $pm.WaitForExit(10000)) { $cleanupErrors+='Owned PresentMon process has not exited; inspect before starting another capture.' }
        }
    } catch { $cleanupErrors+=$_.Exception.Message }
    finally {
        Save-Json 'status.json' @{status='complete';reason=$reason;recorder_pid=$PID;sample_count=$samples;route_elapsed_seconds=$(if ($null -ne $routeStart) { ([Diagnostics.Stopwatch]::GetTimestamp()-$routeStart)/$frequency } else { $null });utc=[DateTimeOffset]::UtcNow.ToString('o');game_was_not_terminated=$true;cleanup_errors=$cleanupErrors;cleanup_verified=($cleanupErrors.Count -eq 0);wpr_cleanup_pending=$ownedWpr}
    }
}
