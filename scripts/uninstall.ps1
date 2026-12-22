param(
  [string]$ProjectRoot = (Get-Location).Path
)
$ErrorActionPreference = "Stop"
$ProjectRoot = (Resolve-Path $ProjectRoot).Path

if (Get-Command git -ErrorAction SilentlyContinue) {
  $prevPref = $ErrorActionPreference; $ErrorActionPreference = "Continue"
  $curr = (& git -C $ProjectRoot config --local --get core.hooksPath 2>$null | Out-String).Trim()
  if ($curr -eq ".agents/githooks") {
    & git -C $ProjectRoot config --local --unset core.hooksPath 2>$null | Out-Null
    Write-Host "UNSET:   git core.hooksPath (.agents/githooks)"
  }
  $ErrorActionPreference = $prevPref
}

if ((Test-Path (Join-Path $ProjectRoot ".agents/.local-agents-md")) -and (Test-Path (Join-Path $ProjectRoot "AGENTS.md"))) {
  Remove-Item (Join-Path $ProjectRoot "AGENTS.md") -Force
  Write-Host "REMOVED: local-only AGENTS.md"
}
$cursorRule = Join-Path $ProjectRoot ".cursor/rules/local-agents.mdc"
if (Test-Path $cursorRule) {
  Remove-Item $cursorRule -Force
  Write-Host "REMOVED: .cursor/rules/local-agents.mdc"
}
$claudeSkills = Join-Path $ProjectRoot ".claude/skills"
if (Test-Path $claudeSkills) {
  Remove-Item $claudeSkills -Recurse -Force
  Write-Host "REMOVED: .claude/skills/"
}
$agentsDir = Join-Path $ProjectRoot ".agents"
if (Test-Path $agentsDir) {
  Remove-Item $agentsDir -Recurse -Force
  Write-Host "REMOVED: .agents/"
}
Write-Host "Clean uninstall complete. Organization repo files untouched."
