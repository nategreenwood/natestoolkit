# Copies SpellBeacon into your World of Warcraft AddOns folder(s).
#
#   .\install.ps1                                   # auto-detect WoW, install to WoW Forever (_forever_)
#   .\install.ps1 -Flavor _forever_, _classic_era_  # several game versions
#   .\install.ps1 -WowPath 'G:\Games\World of Warcraft'
#   .\install.ps1 -KeepAttackAlert                  # don't remove the old AttackAlert addon
#
# SpellBeacon replaces the older AttackAlert addon (its sword is SpellBeacon's Attack Indicator, and both
# use /aa), so an AttackAlert folder in the same AddOns folder is removed unless -KeepAttackAlert is given.
param(
    [string]$WowPath,
    [ValidateSet('_forever_', '_retail_', '_classic_', '_classic_era_', '_anniversary_',
                 '_ptr_', '_xptr_', '_beta_', '_classic_beta_', '_classic_ptr_')]
    [string[]]$Flavor = @('_forever_'),
    [switch]$KeepAttackAlert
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

$source = Join-Path $PSScriptRoot 'SpellBeacon'
foreach ($f in $Flavor) {
    $flavorDir = Join-Path $WowPath $f
    if (-not (Test-Path $flavorDir)) {
        Write-Warning "No $f folder in $WowPath - skipped."
        continue
    }
    $addons = Join-Path $flavorDir 'Interface\AddOns'
    New-Item -ItemType Directory -Force $addons | Out-Null
    $target = Join-Path $addons 'SpellBeacon'
    if (Test-Path $target) { Remove-Item $target -Recurse -Force }
    Copy-Item $source $target -Recurse
    Write-Host "Installed SpellBeacon to $target"

    $old = Join-Path $addons 'AttackAlert'
    if ((Test-Path $old) -and -not $KeepAttackAlert) {
        Remove-Item $old -Recurse -Force
        Write-Host "Removed the old AttackAlert addon from $addons (replaced by SpellBeacon)"
    }
}
Write-Host "Fully restart WoW (new addon), then check SpellBeacon is ticked in the AddOns list."
