param(
    [string]$ToolsPath='E:/GTA6-VIctory-Tools/diagnostics/profiler-fix-20261130',
    [ValidateSet(1,2)][int]$Version=1
)
$ErrorActionPreference='Stop'
$original='E:/GTA6-VIctory-Tools/diagnostics/GPU-bounded.wprp'
if ((Get-FileHash -LiteralPath $original -Algorithm SHA256).Hash -ne 'C10C319BCF74782288A5232C543D4660E8BDCE5F23C75D0533A2367AD3D943AA') { throw 'Original profile identity changed.' }
[xml]$doc=Get-Content -LiteralPath $original -Raw
$profiles=$doc.WindowsPerformanceRecorder.Profiles
$profile=$profiles.Profile
$profileName=if($Version -eq 1){'CpuGpuProof'}else{'CpuGpuProofV2'}
$profile.SetAttribute('Id',($profileName+'.Light.File'))
$profile.SetAttribute('Name',$profileName)
$profile.SetAttribute('LoggingMode','File')
$profile.SetAttribute('Description','Bounded proof capture: CPU scheduling and GPU/presentation; no memory-ring truncation')
foreach($collector in @($profiles.SystemCollector,$profiles.EventCollector)) {
    $collector.BufferSize.SetAttribute('Value','256')
    $collector.Buffers.SetAttribute('Value','128')
}
$dxg=$profiles.EventProvider | Where-Object { $_.GetAttribute('Name') -eq '802ec45a-1e99-4b83-9920-87c98277ba9d' }
if (-not $dxg) { throw 'DxgKrnl provider missing.' }
# Preserve the original keywords and add context, scheduler, HAGS and Present.
# Exact event reference: PresentMon v2.6.0 e13fce6acdb55a808fd8318175a56863e532d95f.
$dxg.Keywords.Keyword.SetAttribute('Value','0x000000000C008A77')
$dxg.CaptureStateOnStart.Keyword.SetAttribute('Value','0x000000000C008A77')
$dxgi=$doc.CreateElement('EventProvider')
$dxgi.SetAttribute('Id','Proof_DXGI')
$dxgi.SetAttribute('Name','ca11c036-0102-4a2d-a6ad-f03cfed5d3c9')
$dxgi.SetAttribute('Level','5')
$keywords=$doc.CreateElement('Keywords');$keyword=$doc.CreateElement('Keyword')
$dxgiMask=if($Version -eq 1){'0x0000000000000002'}else{'0x8000000000000002'}
# V2 tests the full analytic-channel keyword in the pinned DXGI Present
# descriptors. V1 is retained; schema acceptance alone is not coverage proof.
$keyword.SetAttribute('Value',$dxgiMask);[void]$keywords.AppendChild($keyword);[void]$dxgi.AppendChild($keywords)
[void]$profiles.InsertBefore($dxgi,$profile)
$ref=$doc.CreateElement('EventProviderId');$ref.SetAttribute('Value','Proof_DXGI')
[void]$profile.Collectors.EventCollectorId.EventProviders.AppendChild($ref)
$path=Join-Path $ToolsPath ("CpuGpuProof-v$Version.wprp")
$temp=Join-Path $ToolsPath ("CpuGpuProof-v$Version.pending.wprp")
$doc.Save($temp)
if(Test-Path -LiteralPath $path) {
    if((Get-FileHash -LiteralPath $path).Hash -ne (Get-FileHash -LiteralPath $temp).Hash){throw 'Versioned profile exists with different contents; preserve it and use a new version.'}
} else { Copy-Item -LiteralPath $temp -Destination $path }
$output=@(& "$env:SystemRoot/system32/wpr.exe" -profiledetails ($path+'!'+$profileName+'.Light') 2>&1)
if($LASTEXITCODE -ne 0){throw ('WPR profile validation failed: '+($output -join ' '))}
$output | Set-Content -LiteralPath (Join-Path $ToolsPath ("profile-details-v$Version.txt")) -Encoding UTF8
[ordered]@{path=$path;profile=($path+'!'+$profileName+'.Light');sha256=(Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash;mode='File';nominal_buffer_mib=64;schema_validated=$true;runtime_validated=$false;dxgi_keywords=$dxgiMask} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $ToolsPath ("profile-v$Version.json")) -Encoding UTF8
Get-Content -LiteralPath (Join-Path $ToolsPath ("profile-v$Version.json")) -Raw
