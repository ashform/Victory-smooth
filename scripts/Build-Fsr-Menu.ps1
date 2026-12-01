param([string]$SourcePath = 'D:/GTA6-xbox', [switch]$Plan)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath (Join-Path $SourcePath 'crates/victory-core/src/fsr_menu.rs'))) {
    throw 'Select the codex/f3-fsr-menu-20261201 source branch before building this feature.'
}
$experiment = 'E:/GTA6-VIctory-Data/experiments/f3-fsr-menu-20261201'
& (Join-Path $PSScriptRoot 'Build-Local.ps1') -SourcePath $SourcePath -RuntimeManifest (Join-Path $experiment 'runtime.json') -Plan:$Plan
if (-not $Plan) {
    Copy-Item -LiteralPath 'D:/GTA6-VIctory-Builds/latest-build.json' -Destination (Join-Path $experiment 'build.json')
    Write-Host 'F3 menu build ready. Start with Play-Fsr-Menu.ps1.'
}
