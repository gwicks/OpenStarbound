# Builds the Windows ARM64 game and copies it into a runnable folder, separate from any x64 install.
#
#   .\scripts\windows\arm64-deploy.ps1                  # Release -> <Dest>\win
#   .\scripts\windows\arm64-deploy.ps1 -Config Debug    # Debug   -> <Dest>\win-debug
#   .\scripts\windows\arm64-deploy.ps1 -CopyStorageFrom "C:\Program Files (x86)\OpenStarbound\storage"
#
# Layout (both configurations share assets, mods, storage and logs):
#   <Dest>\win\          starbound.exe, starbound_server.exe, tools, SDL3.dll, PDBs, sbinit.config
#   <Dest>\win-debug\    same for Debug
#   <Dest>\mods\  <Dest>\storage\  <Dest>\logs\
#
# Assets are not copied: sbinit.config points at the vanilla assets folder (packed.pak) and at this repo's
# assets folder (opensb), so asset edits in the repo show up without redeploying.
# The game reads sbinit.config from the working directory: start it from inside win\ or win-debug\.

param(
  [ValidateSet('Release', 'Debug')] [string]$Config = 'Release',
  [string]$Dest = (Join-Path (Split-Path -Parent (Resolve-Path "$PSScriptRoot\..\..")) 'OpenStarbound-arm64'),
  [string]$VanillaAssets = 'C:\Program Files (x86)\Steam\steamapps\common\Starbound\assets',
  # Steam Workshop downloads for Starbound (app 211820). The x64 build finds subscribed mods through the Steam
  # API, which has no ARM64 build, so this build lists each downloaded mod folder in sbinit.config instead.
  # Redeploy (-NoBuild is enough) after subscribing or unsubscribing. Pass '' to load no Workshop mods.
  [string]$WorkshopContent = 'C:\Program Files (x86)\Steam\steamapps\workshop\content\211820',
  [string]$CopyStorageFrom,
  [switch]$NoBuild
)

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$preset = "windows-arm64-$($Config.ToLower())"
$binDir = Join-Path $Dest $(if ($Config -eq 'Debug') { 'win-debug' } else { 'win' })

if (-not (Test-Path (Join-Path $VanillaAssets 'packed.pak'))) {
  throw "No packed.pak in '$VanillaAssets'. Pass -VanillaAssets with the folder holding Starbound's packed.pak."
}

if (-not $NoBuild) {
  . "$PSScriptRoot\arm64-env.ps1" | Out-Null
  Push-Location "$repo\source"
  try {
    cmake --preset $preset   # always, so preset changes reach an existing build folder
    if ($LASTEXITCODE) { throw "cmake --preset $preset failed" }
    cmake --build --preset $preset
    if ($LASTEXITCODE) { throw "cmake --build --preset $preset failed" }
  } finally { Pop-Location }
}

foreach ($dir in $binDir, "$Dest\mods", "$Dest\storage", "$Dest\logs") {
  New-Item -ItemType Directory -Force $dir | Out-Null
}

# Binaries. Only the game PDBs, like the x64 CI package; the tools' PDBs are not worth the space.
$dist = Join-Path $repo "build\$preset\dist"   # STAR_DIST_DIR in the preset; one per configuration
if (-not (Test-Path "$dist\starbound.exe")) { throw "No starbound.exe in $dist. Build first (drop -NoBuild)." }
Get-ChildItem $dist -File | Where-Object {
  $_.Extension -in '.exe', '.dll' -or ($_.Extension -eq '.pdb' -and $_.BaseName -like 'starbound*')
} | Where-Object { $_.BaseName -notlike '*_tests' } | Copy-Item -Destination $binDir -Force

# sbinit.config. JSON wants forward slashes; relative paths are relative to the working directory (the bin folder).
$workshopDirs = @()
if ($WorkshopContent -and (Test-Path $WorkshopContent)) {
  $workshopDirs = Get-ChildItem $WorkshopContent -Directory | ForEach-Object { ($_.FullName -replace '\\', '/') + '/' }
}
$sbinit = [ordered]@{
  assetDirectories = @(
    (($VanillaAssets -replace '\\', '/').TrimEnd('/') + '/'),
    ("$repo/assets/" -replace '\\', '/'),
    '../mods/'
  ) + $workshopDirs
  storageDirectory = '../storage/'
  logDirectory     = '../logs/'
}
$sbinit | ConvertTo-Json | Set-Content -Encoding utf8NoBOM (Join-Path $binDir 'sbinit.config')

# Optional one-time copy of saves and settings; never overwrites an existing storage folder.
if ($CopyStorageFrom) {
  if (Get-ChildItem "$Dest\storage" -Force | Select-Object -First 1) {
    Write-Warning "$Dest\storage is not empty; not copying saves over it."
  } else {
    Copy-Item "$CopyStorageFrom\*" "$Dest\storage" -Recurse
    "Copied storage from $CopyStorageFrom"
  }
}

"Deployed $Config to $binDir ($($workshopDirs.Count) Workshop mods)"
"Run: cd `"$binDir`"; .\starbound.exe"
