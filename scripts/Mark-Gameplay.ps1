param(
    [Parameter(Mandatory)][string]$SessionPath,
    [Parameter(Mandatory)][ValidateSet('Start','Scene','Issue','Burst','Stop')][string]$Kind,
    [string]$Scene,
    [string]$Note,
    [ValidateSet('user_chat','assistant','automatic')][string]$Source='user_chat',
    [ValidateRange(2,20)][int]$BurstSeconds=10,
    [string]$SpeakText
)
$ErrorActionPreference='Stop'
if (-not (Test-Path -LiteralPath (Join-Path $SessionPath 'session.json'))) { throw 'Unknown diagnostic session.' }
$folder=Join-Path $SessionPath 'commands'
New-Item -ItemType Directory -Force -Path $folder | Out-Null
$event=[ordered]@{
    kind=$Kind; scene=$Scene; note=$Note; source=$Source; duration_seconds=$BurstSeconds
    received_utc=[DateTimeOffset]::UtcNow.ToString('o'); qpc=[Diagnostics.Stopwatch]::GetTimestamp()
    qpc_frequency=[Diagnostics.Stopwatch]::Frequency
    onset_uncertainty='Marker-write timestamp after assistant processing; actual action or symptom may precede this marker.'
}
$name=([DateTimeOffset]::UtcNow.ToString('yyyyMMddHHmmssfffffff'))+'-'+[Guid]::NewGuid().ToString('N')
$temporary=Join-Path $folder ($name+'.tmp'); $destination=Join-Path $folder ($name+'.json')
[IO.File]::WriteAllText($temporary,($event | ConvertTo-Json -Compress),[Text.UTF8Encoding]::new($false))
Move-Item -LiteralPath $temporary -Destination $destination
$event | ConvertTo-Json -Compress
if ($SpeakText) {
    $notification=[ordered]@{utc=[DateTimeOffset]::UtcNow.ToString('o');qpc=[Diagnostics.Stopwatch]::GetTimestamp();kind='spoken_stage_cue';stage=$Scene;text=$SpeakText;heard_by_user='unconfirmed';speech_call_returned=$false}
    try {
        [Console]::Beep(880,160)
        $voice=New-Object -ComObject SAPI.SpVoice
        $voice.Volume=90
        [void]$voice.Speak($SpeakText,0)
        $notification.speech_call_returned=$true
    } catch { $notification['error']=$_.Exception.Message; Write-Warning 'Spoken cue failed; the marker was still saved.' }
    [IO.File]::AppendAllText((Join-Path $SessionPath 'notifications.jsonl'),(($notification | ConvertTo-Json -Compress)+[Environment]::NewLine),[Text.UTF8Encoding]::new($false))
}
