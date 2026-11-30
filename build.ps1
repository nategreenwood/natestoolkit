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

# Stage a copy so the license travels inside the addon folder (MIT asks for it with every copy)
$stage = Join-Path $dist 'stage'
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Force $stage | Out-Null
Copy-Item $addon (Join-Path $stage 'SpellBeacon') -Recurse
Copy-Item (Join-Path $root 'LICENSE') (Join-Path $stage 'SpellBeacon\LICENSE.txt')

Compress-Archive -Path (Join-Path $stage 'SpellBeacon') -DestinationPath $zip
Remove-Item $stage -Recurse -Force
Write-Host "Built $zip"
