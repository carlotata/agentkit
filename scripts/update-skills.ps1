param(
  [string]$ProjectRoot = (Get-Location).Path
)
$ErrorActionPreference = "Stop"
$ProjectRoot = (Resolve-Path $ProjectRoot).Path
$manifestPath = Join-Path $ProjectRoot ".agents/skills/.installed-manifest.json"

if (-not (Test-Path $manifestPath)) {
  Write-Error "$manifestPath not found. Run setup.ps1 first."
  exit 1
}
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
  Write-Error "git is required to update skills from upstream."
  exit 1
}

function Invoke-GitQuiet {
  param([string[]]$GitArgs)
  $prevPref = $ErrorActionPreference
  $ErrorActionPreference = "Continue"
  $env:GIT_TERMINAL_PROMPT = "0"
  try {
    $out = & git @GitArgs 2>&1
    return @{ Code = $LASTEXITCODE; Output = ($out | Out-String).Trim() }
  } finally {
    $ErrorActionPreference = $prevPref
  }
}

$data = Get-Content $manifestPath -Raw | ConvertFrom-Json
$entries = @($data.installed_skills)
$temp = Join-Path ([System.IO.Path]::GetTempPath()) ("agent-skills-upd-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $temp | Out-Null
$clones = @{}
$updated = 0
$nowUtc = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")

try {
  foreach ($entry in $entries) {
    $name = $entry.name
    $repo = $entry.repo
    $subpath = $entry.subpath
    $oldSha = $entry.commit
    if (-not $repo) { continue }
    if (-not $clones.ContainsKey($repo)) {
      $cdir = Join-Path $temp ([guid]::NewGuid().ToString("N"))
      $res = Invoke-GitQuiet @("clone", "--depth", "1", $repo, $cdir)
      $clones[$repo] = if ($res.Code -eq 0 -and (Test-Path (Join-Path $cdir ".git"))) { $cdir } else { $null }
    }
    $cdir = $clones[$repo]
    if (-not $cdir) { Write-Host "SKIP (offline/unreachable): $name"; continue }
    $sha = (Invoke-GitQuiet @("-C", $cdir, "rev-parse", "--short", "HEAD")).Output
    if (-not $sha) { $sha = "unknown" }
    $src = if ($subpath -eq ".") { $cdir } elseif ($subpath) { Join-Path $cdir $subpath } else { $null }
    if (-not $src -or -not (Test-Path (Join-Path $src "SKILL.md"))) {
      Write-Host "SKIP (subpath changed): $name ($subpath)"; continue
    }
    if ($sha -eq $oldSha -and $entry.source -eq "upstream") {
      Write-Host "UP-TO-DATE: $name ($sha)"; continue
    }
    $dest = Join-Path $ProjectRoot ".agents/skills/$name"
    if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
    New-Item -ItemType Directory -Force -Path $dest | Out-Null
    Get-ChildItem $src -Force | Where-Object { $_.Name -ne ".git" } | ForEach-Object {
      Copy-Item $_.FullName -Destination $dest -Recurse -Force
    }
    $entry.source = "upstream"
    $entry.commit = $sha
    $entry.installed_at = $nowUtc
    $updated++
    Write-Host "UPDATED:    $name ($oldSha -> $sha)"
  }
} finally {
  Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue
}

(@{ installed_skills = $entries } | ConvertTo-Json -Depth 4) | Set-Content -Path $manifestPath -Encoding UTF8
Write-Host "Done. $updated skill(s) updated."
