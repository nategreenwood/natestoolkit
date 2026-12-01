#Requires -Version 7
# Uploads dist\NatesToolkit-<version>.zip to the Nate's Toolkit project on CurseForge.
#
# One-time setup (after your CurseForge project exists):
#   1. Create an API token at https://wow.curseforge.com/account/api-tokens
#      and save it for your Windows user (never commit it):
#        [Environment]::SetEnvironmentVariable('CF_API_TOKEN', '<token>', 'User')
#      then open a new PowerShell window.
#   2. Put the project ID (shown on the project page, "About Project") in NatesToolkit\NatesToolkit.toc:
#        ## X-Curse-Project-ID: 123456
#
# Usage:
#   .\curseforge\publish.ps1                 # upload the version in the .toc as a Release
#   .\curseforge\publish.ps1 -ReleaseType beta
#   .\curseforge\publish.ps1 -ListVersions   # show CurseForge's game versions (to check the Forever match)
param(
    [string]$Token = $env:CF_API_TOKEN,
    [string]$ProjectId,
    [ValidateSet('release', 'beta', 'alpha')]
    [string]$ReleaseType = 'release',
    [string]$VersionMatch = 'forever|camelot',   # which CurseForge game-version type to tag the file with
    [string]$Changelog,                          # path to a markdown file; default = the GitHub release notes
    [switch]$ListVersions
)
$ErrorActionPreference = 'Stop'
$api = 'https://wow.curseforge.com/api'
$root = Split-Path $PSScriptRoot -Parent
$toc = Join-Path (Join-Path $root 'NatesToolkit') 'NatesToolkit.toc'  # portable: also runs in CI on Linux

if (-not $Token) { throw "No API token. Set the CF_API_TOKEN environment variable (see the top of this script)." }
$headers = @{ 'X-Api-Token' = $Token }

$types = Invoke-RestMethod "$api/game/version-types" -Headers $headers
$versions = Invoke-RestMethod "$api/game/versions" -Headers $headers

if ($ListVersions) {
    foreach ($t in $types | Sort-Object id) {
        $latest = $versions | Where-Object gameVersionTypeID -eq $t.id | Sort-Object id -Descending | Select-Object -First 3
        "{0,6}  {1,-32} {2}" -f $t.id, $t.slug, (($latest | ForEach-Object { "$($_.name) [$($_.id)]" }) -join ', ')
    }
    return
}

$tocText = Get-Content $toc -Raw
$version = [regex]::Match($tocText, '(?m)^## Version:\s*(.+?)\s*$').Groups[1].Value
if (-not $ProjectId) { $ProjectId = [regex]::Match($tocText, '(?m)^## X-Curse-Project-ID:\s*(\d+)').Groups[1].Value }
if (-not $ProjectId) { throw "No project ID. Add '## X-Curse-Project-ID: <id>' to NatesToolkit.toc or pass -ProjectId." }

$zip = Join-Path (Join-Path $root 'dist') "NatesToolkit-$version.zip"
if (-not (Test-Path $zip)) { & (Join-Path $root 'build.ps1') }

$matchTypes = $types | Where-Object { $_.slug -match $VersionMatch -or $_.name -match $VersionMatch }
if (-not $matchTypes) { throw "No CurseForge game-version type matches '$VersionMatch'. Run with -ListVersions and pass -VersionMatch." }
$gameVersion = $versions | Where-Object { $matchTypes.id -contains $_.gameVersionTypeID } | Sort-Object id -Descending | Select-Object -First 1
if (-not $gameVersion) { throw "No game versions found for '$VersionMatch'." }

if ($Changelog) {
    $notes = Get-Content $Changelog -Raw
} else {
    $gh = (Get-Command gh -ErrorAction SilentlyContinue).Source
    if (-not $gh) { $gh = 'C:\Program Files\GitHub CLI\gh.exe' }
    $notes = $null
    if ($gh -and (Test-Path $gh)) {
        try { $notes = & $gh release view "v$version" --repo nategreenwood/natestoolkit --json body --jq .body 2>$null } catch {}
    }
    if (-not $notes) { $notes = "Nate's Toolkit $version" }
}

$metadata = @{
    changelog     = ($notes -join "`n")
    changelogType = 'markdown'
    displayName   = "Nate's Toolkit $version"
    gameVersions  = @($gameVersion.id)
    releaseType   = $ReleaseType
} | ConvertTo-Json -Compress

Write-Host "Uploading Nate's Toolkit $version ($ReleaseType) for $($gameVersion.name) to project $ProjectId..."
$result = Invoke-RestMethod "$api/projects/$ProjectId/upload-file" -Method Post -Headers $headers `
    -Form @{ metadata = $metadata; file = Get-Item $zip }
Write-Host "Done - CurseForge file id $($result.id). It appears on the project page once CurseForge has processed it."
