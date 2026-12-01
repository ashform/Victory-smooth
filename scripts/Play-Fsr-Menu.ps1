param([ValidateSet('Launch','Check','Plan')][string]$Mode = 'Launch')
$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'Play-Local.ps1') -Build LatestBuild -Mode $Mode -BuildManifest 'E:/GTA6-VIctory-Data/experiments/f3-fsr-menu-20261201/build.json'
