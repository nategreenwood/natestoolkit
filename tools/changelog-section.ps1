# Prints (or writes to -Out) the CHANGELOG.md section for one version. Used as the release notes.
#   ./tools/changelog-section.ps1 -Version 2.1.0
#   ./tools/changelog-section.ps1 -Version 2.1.0 -Out release-notes.md
param(
    [Parameter(Mandatory)] [string]$Version,
    [string]$Out
)
$ErrorActionPreference = 'Stop'
$file = Join-Path (Split-Path $PSScriptRoot -Parent) 'CHANGELOG.md'
$text = (Get-Content $file -Raw) -replace "`r`n", "`n"
# a section starts at "## [2.1.0]" and runs until the next "## " heading
$pattern = '(?ms)^## \[' + [regex]::Escape($Version) + '\][^\n]*\n(.*?)(?=^## |\z)'
$m = [regex]::Match($text, $pattern)
if (-not $m.Success) { throw "CHANGELOG.md has no section for $Version - add '## [$Version]' before releasing." }
$body = $m.Groups[1].Value.Trim()
if ($Out) { Set-Content -Path $Out -Value $body -Encoding utf8 } else { $body }
