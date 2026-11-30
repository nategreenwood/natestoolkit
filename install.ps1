# Copies Nate's Toolkit into your World of Warcraft AddOns folder(s).
#
#   .\install.ps1                                   # auto-detect WoW, install to WoW Forever (_forever_)
#   .\install.ps1 -Flavor _forever_, _classic_era_  # several game versions
#   .\install.ps1 -WowPath 'G:\Games\World of Warcraft'
#   .\install.ps1 -KeepOld                          # don't remove the old SpellBeacon / AttackAlert addons
#
# Nate's Toolkit is the renamed SpellBeacon (which itself replaced AttackAlert). Both old addons would clash
# with it (same frames, /aa), so their folders are removed unless -KeepOld is given.
# Settings: the first time, your SpellBeacon settings are copied to Nate's Toolkit's settings file
# (WTF\Account\<account>\SavedVariables\NatesToolkit.lua). Close WoW before installing so it picks them up.
param(
    [string]$WowPath,
    [ValidateSet('_forever_', '_retail_', '_classic_', '_classic_era_', '_anniversary_',
                 '_ptr_', '_xptr_', '_beta_', '_classic_beta_', '_classic_ptr_')]
    [string[]]$Flavor = @('_forever_'),
    [switch]$KeepOld
)
$ErrorActionPreference = 'Stop'

function Test-WowRoot($p) { $p -and (Test-Path (Join-Path $p '.build.info')) }

if (-not $WowPath) {
    $db = 'C:\ProgramData\Battle.net\Agent\product.db'
    if (Test-Path $db) {
        $text = [IO.File]::ReadAllText($db, [Text.Encoding]::ASCII)
        $WowPath = [regex]::Matches($text, '[A-Za-z]:/[ -~]*?World of Warcraft') |
            ForEach-Object { $_.Value -replace '/', '\' } |
            Where-Object { Test-WowRoot $_ } | Select-Object -First 1
    }
}
if (-not $WowPath) {
    foreach ($key in 'HKLM:\SOFTWARE\WOW6432Node\Blizzard Entertainment\World of Warcraft',
                     'HKLM:\SOFTWARE\Blizzard Entertainment\World of Warcraft') {
        try {
            $p = (Get-ItemProperty $key -ErrorAction Stop).InstallPath
            if ($p) { $p = Split-Path $p.TrimEnd('\') -Parent; if (Test-WowRoot $p) { $WowPath = $p; break } }
        } catch {}
    }
}
if (-not $WowPath) {
    $WowPath = Get-PSDrive -PSProvider FileSystem | ForEach-Object {
        Join-Path $_.Root 'Program Files (x86)\World of Warcraft'
        Join-Path $_.Root 'Games\World of Warcraft'
        Join-Path $_.Root 'World of Warcraft'
    } | Where-Object { Test-WowRoot $_ } | Select-Object -First 1
}
if (-not (Test-WowRoot $WowPath)) {
    throw "Could not find World of Warcraft. Re-run with -WowPath 'X:\path\to\World of Warcraft'"
}

if (Get-Process -Name 'Wow*' -ErrorAction SilentlyContinue) {
    Write-Warning "WoW is running. Exit the game fully before playing with the new version (and so settings carry over)."
}

$source = Join-Path $PSScriptRoot 'NatesToolkit'
foreach ($f in $Flavor) {
    $flavorDir = Join-Path $WowPath $f
    if (-not (Test-Path $flavorDir)) {
        Write-Warning "No $f folder in $WowPath - skipped."
        continue
    }
    $addons = Join-Path $flavorDir 'Interface\AddOns'
    New-Item -ItemType Directory -Force $addons | Out-Null
    $target = Join-Path $addons 'NatesToolkit'
    if (Test-Path $target) { Remove-Item $target -Recurse -Force }
    Copy-Item $source $target -Recurse
    Write-Host "Installed Nate's Toolkit to $target"

    if (-not $KeepOld) {
        foreach ($oldName in 'SpellBeacon', 'AttackAlert') {
            $old = Join-Path $addons $oldName
            if (Test-Path $old) {
                Remove-Item $old -Recurse -Force
                Write-Host "Removed the old $oldName addon (replaced by Nate's Toolkit)"
            }
        }
    }

    # carry SpellBeacon settings over, once per account
    foreach ($sv in Get-ChildItem (Join-Path $flavorDir 'WTF\Account\*\SavedVariables\SpellBeacon.lua') -ErrorAction SilentlyContinue) {
        $newFile = Join-Path $sv.DirectoryName 'NatesToolkit.lua'
        if (-not (Test-Path $newFile)) {
            $text = [IO.File]::ReadAllText($sv.FullName) -replace '\bSpellBeaconDB\b', 'NatesToolkitDB'
            [IO.File]::WriteAllText($newFile, $text)
            Write-Host "Copied your SpellBeacon settings to $newFile"
        }
    }
}
Write-Host "Fully restart WoW (renamed addon), then check Nate's Toolkit is ticked in the AddOns list."
