# Packages Nate's Toolkit into dist\NatesToolkit-<version>.zip (one top-level Nate's Toolkit folder).
$ErrorActionPreference = 'Stop'

$root  = $PSScriptRoot
$addon = Join-Path $root 'NatesToolkit'
$toc   = Join-Path $addon 'NatesToolkit.toc'
$version = (Select-String -Path $toc -Pattern '^## Version:\s*(.+)$').Matches[0].Groups[1].Value.Trim()

$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Force $dist | Out-Null
$zip = Join-Path $dist "NatesToolkit-$version.zip"
if (Test-Path $zip) { Remove-Item $zip -Force }

# Stage a copy so the license travels inside the addon folder (MIT asks for it with every copy)
$stage = Join-Path $dist 'stage'
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Force $stage | Out-Null
Copy-Item $addon (Join-Path $stage 'NatesToolkit') -Recurse
# Join-Path with separate parts (not 'a\b') so this also runs on Linux build machines (CI)
Copy-Item (Join-Path $root 'LICENSE') (Join-Path (Join-Path $stage 'NatesToolkit') 'LICENSE.txt')

Compress-Archive -Path (Join-Path $stage 'NatesToolkit') -DestinationPath $zip
Remove-Item $stage -Recurse -Force
Write-Host "Built $zip"
