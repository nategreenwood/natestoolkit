# Packages SpellBeacon into dist\SpellBeacon-<version>.zip (one top-level SpellBeacon folder).
$ErrorActionPreference = 'Stop'

$root  = $PSScriptRoot
$addon = Join-Path $root 'SpellBeacon'
$toc   = Join-Path $addon 'SpellBeacon.toc'
$version = (Select-String -Path $toc -Pattern '^## Version:\s*(.+)$').Matches[0].Groups[1].Value.Trim()

$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Force $dist | Out-Null
$zip = Join-Path $dist "SpellBeacon-$version.zip"
if (Test-Path $zip) { Remove-Item $zip -Force }

Compress-Archive -Path $addon -DestinationPath $zip
Write-Host "Built $zip"
