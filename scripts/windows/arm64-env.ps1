# Sets up the current PowerShell session for the Windows ARM64 build (LLVM + xwin + vcpkg, no Visual Studio).
# Dot-source it so the changes stay in your session:
#
#   . .\scripts\windows\arm64-env.ps1
#   cd source
#   cmake --preset windows-arm64-release
#   cmake --build --preset windows-arm64-release
#
# Override any location by setting the variable before running this script.

function Set-DefaultEnv([string]$Name, [string]$Value) {
  if (-not [Environment]::GetEnvironmentVariable($Name, 'Process')) {
    [Environment]::SetEnvironmentVariable($Name, $Value, 'Process')
  }
}

Set-DefaultEnv 'VCPKG_ROOT'                 "$HOME\work\vcpkg"
Set-DefaultEnv 'XWIN_ROOT'                  'C:\dev\xwin'
Set-DefaultEnv 'VCPKG_DOWNLOADS'            'C:\dev\vcpkg-cache\downloads'
Set-DefaultEnv 'VCPKG_DEFAULT_BINARY_CACHE' 'C:\dev\vcpkg-cache\binary'
$env:VCPKG_FORCE_SYSTEM_BINARIES = '1'   # use our cmake/ninja/git instead of downloading vcpkg's own
$env:VCPKG_KEEP_ENV_VARS = 'PATH'        # vcpkg otherwise gives port builds a minimal PATH without ninja

foreach ($dir in $env:VCPKG_DOWNLOADS, $env:VCPKG_DEFAULT_BINARY_CACHE) {
  New-Item -ItemType Directory -Force $dir | Out-Null   # vcpkg errors out if the binary cache folder is missing
}

# xwin names its ARM64 library folders "aarch64"; ports that read the SDK directly (opengl) look for "arm64".
# Symlinks need Developer Mode or an elevated shell.
foreach ($dir in "$env:XWIN_ROOT\sdk\lib\um", "$env:XWIN_ROOT\sdk\lib\ucrt", "$env:XWIN_ROOT\crt\lib") {
  if ((Test-Path "$dir\aarch64") -and -not (Test-Path "$dir\arm64")) {
    New-Item -ItemType SymbolicLink -Path "$dir\arm64" -Target 'aarch64' | Out-Null
  }
}

# Find a real pwsh.exe. vcpkg crashes on the Microsoft Store's app-alias pwsh.exe in WindowsApps,
# which is not a real file. Prefer a normal install; otherwise use the Store package's real folder,
# looked up each time so a Store update does not break it.
$pwshDir = $null
if (Test-Path "$env:ProgramFiles\PowerShell\7\pwsh.exe") {
  $pwshDir = "$env:ProgramFiles\PowerShell\7"
} else {
  $store = Get-AppxPackage Microsoft.PowerShell -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($store -and (Test-Path (Join-Path $store.InstallLocation 'pwsh.exe'))) { $pwshDir = $store.InstallLocation }
}
if (-not $pwshDir) { Write-Warning 'No real pwsh.exe found; vcpkg will crash on the Store alias. Install PowerShell with winget.' }

# Rebuild PATH: our tools first, then everything else minus the Store PowerShell alias folder,
# which the Store PowerShell puts at the front of PATH when it starts.
$front = @($pwshDir, 'C:\dev\bin', "$env:ProgramFiles\CMake\bin", "$env:ProgramFiles\LLVM\bin") | Where-Object { $_ -and (Test-Path $_) }
$rest = $env:PATH -split ';' | Where-Object {
  $_ -and ($_ -notlike '*\WindowsApps\Microsoft.PowerShell_*') -and ($front -notcontains $_)
}
$env:PATH = (@($front) + @($rest)) -join ';'

# Report what the build will use.
$ok = $true
foreach ($tool in 'pwsh', 'cmake', 'ninja', 'clang-cl', 'lld-link', 'llvm-rc', 'git') {
  $cmd = Get-Command $tool -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($cmd) { '{0,-9} {1}' -f $tool, $cmd.Source } else { Write-Warning "$tool not found on PATH"; $ok = $false }
}
foreach ($p in "$env:VCPKG_ROOT\vcpkg.exe", "$env:XWIN_ROOT\crt\lib\aarch64\msvcrt.lib", "$env:XWIN_ROOT\sdk\lib\um\aarch64\kernel32.lib") {
  if (-not (Test-Path $p)) { Write-Warning "Missing: $p"; $ok = $false }
}
if ($ok) { 'Environment ready for cmake --preset windows-arm64-release' }
