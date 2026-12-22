# AgentKit v2.5.0 — One-Line Remote Installer (Windows PowerShell)
# Usage:
#   irm https://raw.githubusercontent.com/carlotata/agentkit/main/install.ps1 | iex
$ErrorActionPreference = "Stop"

$RepoUrl = if ($env:AGENTKIT_REPO) { $env:AGENTKIT_REPO } else { "https://github.com/carlotata/agentkit.git" }
$Branch = if ($env:AGENTKIT_BRANCH) { $env:AGENTKIT_BRANCH } else { "main" }
$TargetProject = (Get-Location).Path

$TmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("agentkit-install-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $TmpDir | Out-Null

try {
  Write-Host "Fetching AgentKit ($Branch) into temporary directory..."
  $PkgDir = $null

  if (Get-Command git -ErrorAction SilentlyContinue) {
    $env:GIT_TERMINAL_PROMPT = "0"
    $CloneDir = Join-Path $TmpDir "agentkit"
    & git clone --depth 1 --branch $Branch $RepoUrl $CloneDir 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0 -and (Test-Path (Join-Path $CloneDir "scripts/setup.ps1"))) {
      $PkgDir = $CloneDir
    }
  }

  if (-not $PkgDir) {
    $ZipUrl = ($RepoUrl -replace '\.git$', '') + "/archive/refs/heads/$Branch.zip"
    $ZipFile = Join-Path $TmpDir "agentkit.zip"
    Invoke-WebRequest -Uri $ZipUrl -OutFile $ZipFile -UseBasicParsing
    Expand-Archive -Path $ZipFile -DestinationPath $TmpDir -Force
    $Extracted = Get-ChildItem -Path $TmpDir -Directory | Select-Object -First 1
    if ($Extracted) { $PkgDir = $Extracted.FullName }
  }

  $SetupScript = if ($PkgDir) { Join-Path $PkgDir "scripts/setup.ps1" } else { $null }
  if (-not $SetupScript -or -not (Test-Path $SetupScript)) {
    throw "Could not locate scripts/setup.ps1 in downloaded AgentKit package."
  }

  & powershell -ExecutionPolicy Bypass -File $SetupScript -ProjectRoot $TargetProject -Prune
} finally {
  Remove-Item $TmpDir -Recurse -Force -ErrorAction SilentlyContinue
}
