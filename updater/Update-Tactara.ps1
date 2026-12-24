# Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
# SPDX-License-Identifier: GPL-3.0-only

# Tactara updater (Windows), for both downloads:
#   "Update Tactara.bat"         Tactara Forever, in World of Warcraft\_forever_
#   "Update Tactara Retail.bat"  Tactara for the main game, in World of Warcraft\_retail_
# Each has a "(testing)" twin that takes the newest test build instead.
#
# What it does:
#   1. Finds that game's Interface\AddOns folder (remembers it after the
#      first run, separately for each game; asks you if it can't find it).
#   2. Checks GitHub for the newest Tactara release. The "(testing)" ones
#      take the newest test build instead (pre-releases that haven't gone
#      to CurseForge yet), for trying changes early.
#   3. If it's newer than what you have, backs up your current copy
#      (next to this script, in "backup") and installs the new one. It
#      checks the download is for that game before installing it: the
#      Forever one is Tactara-X.zip, the main game's TactaraRetail-X.zip.
# Your own rotation edits are stored by WoW in WTF\...\SavedVariables,
# not in the addon folder, so updating never touches them.
#
# Before 0.5.0 the addon was called Cadence (WoW Forever only). If that old
# folder is still in AddOns, the updater moves it to "backup" (so it doesn't
# load next to Tactara) and copies its saved settings over to Tactara's, once.

param(
  [switch]$Force,    # reinstall even if you're up to date
  [switch]$Testing,  # newest build including test builds (pre-releases)
  [switch]$Retail    # the main game (_retail_) instead of WoW Forever
)

$ErrorActionPreference = 'Stop'
$Repo = 'Zudryx/Tactara'   # GitHub owner/name
if ($Retail) {
  $GameName = 'the main game (_retail_)'
  $Flavors = @('_retail_')
  $AssetPattern = 'TactaraRetail-*.zip'
  $ConfigPath = Join-Path $PSScriptRoot 'tactara-updater-retail.json'
} else {
  $GameName = 'WoW Forever'
  $Flavors = @('_forever_', 'forever')
  $AssetPattern = 'Tactara-*.zip'       # the Forever zip; never TactaraRetail-*.zip or TactaraUpdater.zip
  $ConfigPath = Join-Path $PSScriptRoot 'tactara-updater.json'
}
$Headers = @{ 'User-Agent' = 'Tactara-Updater'; 'Accept' = 'application/vnd.github+json' }

try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}

function Find-AddOnsFolder {
  # 1) remembered from last time (or by the updater's old-name copy in this folder)
  $remembered = @($ConfigPath)
  if (-not $Retail) { $remembered += (Join-Path $PSScriptRoot 'cadence-updater.json') }
  foreach ($path in $remembered) {
    if (-not (Test-Path $path)) { continue }
    try {
      $cfg = Get-Content $path -Raw | ConvertFrom-Json
      if ($cfg.AddOns -and (Test-Path $cfg.AddOns)) { return $cfg.AddOns }
    } catch {}
  }

  # 2) Battle.net's install location + common places
  $roots = New-Object System.Collections.Generic.List[string]
  foreach ($key in @('HKLM:\SOFTWARE\WOW6432Node\Blizzard Entertainment\World of Warcraft',
                     'HKLM:\SOFTWARE\Blizzard Entertainment\World of Warcraft')) {
    try {
      $p = (Get-ItemProperty -Path $key -ErrorAction Stop).InstallPath
      if ($p) {
        $p = $p.TrimEnd('\')
        $roots.Add($p)
        $roots.Add((Split-Path $p -Parent))   # InstallPath usually points at ...\_retail_
      }
    } catch {}
  }
  foreach ($drive in @('C', 'D', 'E', 'F')) {
    foreach ($sub in @('Program Files (x86)\World of Warcraft', 'Program Files\World of Warcraft',
                       'World of Warcraft', 'Games\World of Warcraft', 'Battle.net\World of Warcraft')) {
      $roots.Add("${drive}:\$sub")
    }
  }
  foreach ($root in ($roots | Select-Object -Unique)) {
    foreach ($flavor in $Flavors) {
      $game = Join-Path $root $flavor
      if (Test-Path $game) {
        $addons = Join-Path $game 'Interface\AddOns'
        New-Item -ItemType Directory -Force -Path $addons | Out-Null
        return $addons
      }
    }
  }

  # 3) ask
  Write-Host "Couldn't find $GameName automatically. Please pick your World of Warcraft\$($Flavors[0]) folder."
  Add-Type -AssemblyName System.Windows.Forms
  $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
  $dialog.Description = "Select your World of Warcraft\$($Flavors[0]) folder"
  if ($dialog.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { throw 'No folder selected.' }
  $picked = $dialog.SelectedPath
  if ((Split-Path $picked -Leaf) -ieq 'AddOns') { return $picked }
  if ((Split-Path $picked -Leaf) -ieq 'Interface') { $addons = Join-Path $picked 'AddOns' }
  else { $addons = Join-Path $picked 'Interface\AddOns' }
  New-Item -ItemType Directory -Force -Path $addons | Out-Null
  return $addons
}

# The Interface numbers a Tactara.toc is for: 100000 and up is the main
# game (Midnight is 120107), below that WoW Forever (16001).
function Test-TocForThisGame($toc) {
  $m = Select-String -Path $toc -Pattern '^## Interface:\s*(.+)$' | Select-Object -First 1
  if (-not $m) { return $false }
  $nums = $m.Matches[0].Groups[1].Value -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^\d+$' }
  if (-not $nums) { return $false }
  foreach ($n in $nums) {
    $i = [int]$n
    if ($Retail -and $i -lt 100000) { return $false }
    if (-not $Retail -and $i -ge 100000) { return $false }
  }
  return $true
}

function Get-InstalledVersion($addons) {
  $toc = Join-Path $addons 'Tactara\Tactara.toc'
  if (-not (Test-Path $toc)) { return $null }
  $m = Select-String -Path $toc -Pattern '^## Version:\s*([\d\.]+)' | Select-Object -First 1
  if ($m) { return $m.Matches[0].Groups[1].Value }
  return $null
}

#---------------------------------------------------------------------------
# One-time move from the old name (Cadence, before 0.5.0)
#---------------------------------------------------------------------------

# Only touch a Cadence folder that is this addon's earlier version.
function Test-OldInstall($addons) {
  $dir = Join-Path $addons 'Cadence'
  $toc = Join-Path $dir 'Cadence.toc'
  if (-not (Test-Path $toc)) { return $false }
  if (-not (Test-Path (Join-Path $dir 'Rotations\Warrior.lua'))) { return $false }
  return [bool](Select-String -Path $toc -Pattern 'CadenceCharDB' -SimpleMatch -Quiet)
}

function Test-WoWRunning {
  return [bool](Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -like 'Wow*' })
}

# Copy each old SavedVariables file to Tactara.lua with the variables renamed.
# Skips any character that already has Tactara settings.
function Copy-OldSettings($addons) {
  $game = Split-Path (Split-Path $addons -Parent) -Parent   # AddOns -> Interface -> _forever_
  $accounts = Join-Path $game 'WTF\Account'
  if (-not (Test-Path $accounts)) { return 0 }
  $utf8 = New-Object System.Text.UTF8Encoding($false)   # no BOM
  $copied = 0
  $files = Get-ChildItem -Path $accounts -Recurse -File -Filter 'Cadence.lua' -ErrorAction SilentlyContinue |
    Where-Object { $_.Directory.Name -ieq 'SavedVariables' }
  foreach ($file in $files) {
    $target = Join-Path $file.DirectoryName 'Tactara.lua'
    if (Test-Path $target) { continue }
    $text = [System.IO.File]::ReadAllText($file.FullName)
    $account = ($text -match '(?m)^CadenceDB\s*=') -and ($text -match '\["hideErrors"\]')
    $char = ($text -match '(?m)^CadenceCharDB\s*=') -and ($text -match '\["active"\]')
    if (-not ($account -or $char)) { continue }
    $text = $text -replace '(?m)^CadenceDB(\s*=)', 'TactaraDB$1' -replace '(?m)^CadenceCharDB(\s*=)', 'TactaraCharDB$1'
    [System.IO.File]::WriteAllText($target, $text, $utf8)
    $copied++
  }
  return $copied
}

# Move the old folder out of AddOns (into backup) so WoW doesn't load both.
function Move-OldInstall($addons) {
  $old = Join-Path $addons 'Cadence'
  $backupRoot = Join-Path $PSScriptRoot 'backup'
  New-Item -ItemType Directory -Force -Path $backupRoot | Out-Null
  $dest = Join-Path $backupRoot ('Cadence-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
  Copy-Item -Path $old -Destination $dest -Recurse
  Remove-Item -Path $old -Recurse -Force
  return $dest
}

function Test-Newer($latest, $installed) {
  if (-not $installed) { return $true }
  try { return ([version]$latest) -gt ([version]$installed) } catch { return $latest -ne $installed }
}

try {
  Write-Host ''
  Write-Host "  Tactara updater for $GameName" -ForegroundColor Cyan
  Write-Host '  ------------------------------------'

  $addons = Find-AddOnsFolder
  $lastTag = $null
  try { if (Test-Path $ConfigPath) { $lastTag = (Get-Content $ConfigPath -Raw | ConvertFrom-Json).InstalledTag } } catch {}
  @{ AddOns = $addons; InstalledTag = $lastTag } | ConvertTo-Json | Set-Content -Path $ConfigPath -Encoding UTF8
  Write-Host "  AddOns folder: $addons"

  $installed = Get-InstalledVersion $addons
  $hasOld = (-not $Retail) -and (Test-OldInstall $addons)
  if ($hasOld -and (Test-WoWRunning)) {
    throw 'Cadence is now called Tactara. Close WoW completely, then run this again so your settings come along.'
  }
  if ((-not $Retail) -and ($hasOld -or -not $installed)) {
    $copied = Copy-OldSettings $addons
    if ($copied -gt 0) { Write-Host "  Carried your settings over to Tactara ($copied file(s))." -ForegroundColor Green }
  }
  # Each game has its own releases and test builds (pre-releases) there, so
  # take the newest one that has this game's zip.
  $all = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases?per_page=100" -Headers $Headers
  $release = $all | Where-Object {
    $hasZip = @($_.assets | Where-Object { $_.name -like $AssetPattern }).Count -gt 0
    $hasZip -and (-not $_.draft) -and ($Testing -or (-not $_.prerelease))
  } | Select-Object -First 1
  if (-not $release) {
    if ($Retail -and -not $Testing) {
      throw 'There is no release for the main game yet. Use "Update Tactara Retail (testing).bat" for now.'
    }
    throw "No Tactara release found for $GameName."
  }
  $latest = $release.tag_name -replace '^(retail-)?v', ''
  $shown = if ($installed) { $installed } else { 'not installed' }
  $label = if ($Testing) { 'Newest (test builds included)' } else { 'Latest' }
  Write-Host "  Installed: $shown    ${label}: $latest"

  $upToDate = if ($Testing) { $lastTag -eq $release.tag_name } else { -not (Test-Newer $latest $installed) }
  if (-not $Force -and $upToDate) {
    Write-Host ''
    Write-Host '  You already have the latest Tactara.' -ForegroundColor Green
    if ($hasOld) { Write-Host "  Moved the old Cadence folder out of AddOns: $(Move-OldInstall $addons)" }
    return
  }

  $asset = $release.assets | Where-Object { $_.name -like $AssetPattern } | Select-Object -First 1   # the addon, not TactaraUpdater.zip
  if (-not $asset) { throw "Release $latest has no Tactara zip attached for $GameName." }

  $tmp = Join-Path $env:TEMP ('tactara-update-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $tmp | Out-Null
  $zip = Join-Path $tmp $asset.name
  Write-Host "  Downloading $($asset.name) ..."
  Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $zip -Headers $Headers -UseBasicParsing
  Expand-Archive -Path $zip -DestinationPath $tmp -Force
  $new = Join-Path $tmp 'Tactara'
  if (-not (Test-Path (Join-Path $new 'Tactara.toc'))) { throw 'The download looks wrong (no Tactara.toc inside).' }
  if (-not (Test-TocForThisGame (Join-Path $new 'Tactara.toc'))) {
    throw "The download isn't Tactara for $GameName, so it wasn't installed."
  }

  $dest = Join-Path $addons 'Tactara'
  $backup = $null
  if (Test-Path $dest) {
    # keep a copy outside the AddOns folder so WoW doesn't try to load it
    $backupRoot = Join-Path $PSScriptRoot 'backup'
    $label = if ($installed) { $installed } else { 'unknown' }
    $backup = Join-Path $backupRoot ("Tactara-$label-" + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    New-Item -ItemType Directory -Force -Path $backupRoot | Out-Null
    Copy-Item -Path $dest -Destination $backup -Recurse
    Remove-Item -Path $dest -Recurse -Force
    Write-Host "  Old version backed up to: $backup"
  }
  try {
    Copy-Item -Path $new -Destination $dest -Recurse
  } catch {
    # put the old version back so the addon keeps working
    if ($backup -and (Test-Path $backup)) {
      if (Test-Path $dest) { Remove-Item -Path $dest -Recurse -Force -ErrorAction SilentlyContinue }
      Copy-Item -Path $backup -Destination $dest -Recurse
      Write-Host '  Install failed - your previous version was restored.' -ForegroundColor Yellow
    }
    throw
  }
  Remove-Item -Path $tmp -Recurse -Force -ErrorAction SilentlyContinue
  # only now that Tactara is in place, so a failed download never leaves you with neither
  if ($hasOld) { Write-Host "  Moved the old Cadence folder out of AddOns: $(Move-OldInstall $addons)" }

  @{ AddOns = $addons; InstalledTag = $release.tag_name } | ConvertTo-Json | Set-Content -Path $ConfigPath -Encoding UTF8

  Write-Host ''
  Write-Host "  Tactara $latest installed." -ForegroundColor Green
  if ($release.prerelease) {
    $normal = if ($Retail) { 'Update Tactara Retail.bat' } else { 'Update Tactara.bat' }
    Write-Host "  This is a test build. ""$normal"" goes back to the normal releases." -ForegroundColor Yellow
  }
  Write-Host '  If WoW is running, type /reload in game.'
  if ($release.body) {
    Write-Host ''
    Write-Host '  What changed:' -ForegroundColor Cyan
    $release.body -split "`n" | ForEach-Object { Write-Host "    $_" }
  }
}
catch {
  Write-Host ''
  Write-Host "  Update failed: $($_.Exception.Message)" -ForegroundColor Red
  Write-Host '  If WoW is open, close the game or the AddOns window and try again.'
  exit 1
}
