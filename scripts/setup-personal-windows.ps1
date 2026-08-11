[CmdletBinding()]
param(
  [ValidateSet("Setup", "Dev", "Build")]
  [string]$Mode = "Setup",
  [string]$DevInstance = "personal-windows"
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

function Require-Command {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Name,
    [Parameter(Mandatory = $true)]
    [string]$InstallHint
  )

  if (-not (Get-Command $Name -ErrorAction SilentlyContinue)) {
    throw "Missing '$Name'. $InstallHint"
  }
}

if (-not $IsWindows) {
  throw "This script must run in PowerShell on Windows."
}

if (-not (Test-Path (Join-Path $PSScriptRoot "..\package.json"))) {
  throw "Run the script from a complete T3 Code checkout."
}

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
Set-Location $repoRoot

Require-Command "git" "Install Git for Windows, then open a new PowerShell session."
Require-Command "vp" "Install Vite+ with: irm https://vite.plus/ps1 | iex"
Require-Command "node" "Install the Node version required by package.json."
Require-Command "rustup" "Install rustup with: winget install --id Rustlang.Rustup -e"
Require-Command "cargo" "Install the stable Rust toolchain through rustup."

$manifest = Get-Content (Join-Path $repoRoot "package.json") -Raw | ConvertFrom-Json
$requiredNode = $manifest.engines.node.Trim()
$installedNodeText = (node --version).Trim().TrimStart("v")
Write-Host "Repository: $repoRoot"
Write-Host "Required Node: $requiredNode"
Write-Host "Package manager: $($manifest.packageManager)"
Write-Host "Installed Node: v$installedNodeText"
Write-Host "Installed Vite+: $(vp --version)"

if ($requiredNode -match "^\^(\d+)\.(\d+)\.(\d+)$") {
  $minimumNode = [version]::new([int]$Matches[1], [int]$Matches[2], [int]$Matches[3])
  $installedNode = [version]$installedNodeText
  if ($installedNode.Major -ne $minimumNode.Major -or $installedNode -lt $minimumNode) {
    throw "Node v$installedNodeText does not satisfy $requiredNode. Install the required Node release, then rerun this script."
  }
}

$originUrl = (git remote get-url origin).Trim()
if ($originUrl -notmatch "github\.com[/:]user-416/t3code(?:\.git)?$") {
  throw "origin must point to the personal fork https://github.com/user-416/t3code.git; found '$originUrl'."
}

$upstreamUrl = "https://github.com/pingdotgg/t3code.git"
$upstreamExists = git remote 2>$null | Select-String -SimpleMatch "upstream"
if ($upstreamExists) {
  git remote set-url upstream $upstreamUrl
} else {
  git remote add upstream $upstreamUrl
}

git config --local core.autocrlf false
git config --local core.longpaths true
git fetch origin --prune --tags
git fetch upstream --prune --tags

$rustTarget = "x86_64-pc-windows-msvc"
$installedTargets = rustup target list --installed
if ($installedTargets -notcontains $rustTarget) {
  rustup target add $rustTarget
}

$vswhere = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio\Installer\vswhere.exe"
if (-not (Test-Path $vswhere)) {
  throw "Visual Studio Build Tools are missing. Install the Desktop development with C++ workload and Windows SDK."
}

$vctools = & $vswhere -products * -latest -requires Microsoft.VisualStudio.Workload.VCTools -property installationPath
if (-not $vctools) {
  throw "Visual Studio Desktop development with C++ is missing. Add Microsoft.VisualStudio.Workload.VCTools."
}

# The VS 2022 catalog names the latest-toolset Spectre component
# Microsoft.VisualStudio.Component.VC.Runtimes.x86.x64.Spectre; the
# VC.Tools.x86.x64.Spectre id does not exist there.
$spectre = & $vswhere -products * -latest -requires Microsoft.VisualStudio.Component.VC.Runtimes.x86.x64.Spectre -property installationPath
if (-not $spectre) {
  throw "Spectre-mitigated MSVC libraries are missing. Add Microsoft.VisualStudio.Component.VC.Runtimes.x86.x64.Spectre."
}

vp i

if ($Mode -eq "Dev") {
  $previousDevInstance = $env:T3CODE_DEV_INSTANCE
  $previousT3Home = $env:T3CODE_HOME
  try {
    $env:T3CODE_DEV_INSTANCE = $DevInstance
    # dev-runner only defaults to a checkout-local .t3 inside a linked git
    # worktree; a primary clone would land on the shared ~/.t3. Pin the home
    # to this checkout so dev state never mixes with a packaged install.
    if (-not $env:T3CODE_HOME) {
      $env:T3CODE_HOME = Join-Path $repoRoot ".t3"
    }
    vp run dev:desktop
  } finally {
    $env:T3CODE_DEV_INSTANCE = $previousDevInstance
    $env:T3CODE_HOME = $previousT3Home
  }
} elseif ($Mode -eq "Build") {
  Write-Warning "The local Windows build does not bundle the Linux node-pty binary used by WSL. Use the Personal Windows Desktop workflow for a complete packaged build."
  $previousUpdateRepository = $env:T3CODE_DESKTOP_UPDATE_REPOSITORY
  try {
    $env:T3CODE_DESKTOP_UPDATE_REPOSITORY = "user-416/t3code"
    vp run dist:desktop:win:x64
  } finally {
    $env:T3CODE_DESKTOP_UPDATE_REPOSITORY = $previousUpdateRepository
  }
}

Write-Host "Windows $Mode completed."
