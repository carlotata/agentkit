param(
  [string]$ProjectRoot = (Get-Location).Path,
  [string]$Profiles = "core",
  [switch]$NoAutoDetect,
  [switch]$Prune,
  [switch]$NoGitHooks,
  [switch]$Update,
  [switch]$Offline,
  [switch]$ClaudeLink,
  [switch]$NoClaudeLink,
  [switch]$GeminiLink,
  [switch]$NoGeminiLink
)

$ErrorActionPreference = "Stop"
$PackageDir = Split-Path -Parent $PSScriptRoot
$ProjectRoot = (Resolve-Path $ProjectRoot).Path

Write-Host "Package:  $PackageDir"
Write-Host "Project:  $ProjectRoot (AgentKit v2.5.0 — Lean 2026 Stack · strictly local / org-safe)"

function Invoke-GitQuiet {
  param([string[]]$GitArgs)
  $prevPref = $ErrorActionPreference
  $ErrorActionPreference = "Continue"
  $env:GIT_TERMINAL_PROMPT = "0"
  try {
    $out = & git @GitArgs 2>&1
    $code = $LASTEXITCODE
    return @{ Code = $code; Output = ($out | Out-String).Trim() }
  } finally {
    $ErrorActionPreference = $prevPref
  }
}

$hasGit = $null -ne (Get-Command git -ErrorAction SilentlyContinue)
$isGit = $false
if ($hasGit -and (Invoke-GitQuiet @("-C", $ProjectRoot, "rev-parse", "--is-inside-work-tree")).Code -eq 0) {
  $isGit = $true
}

function Test-GitTracked($RelPath) {
  if (-not $isGit) { return $false }
  return ((Invoke-GitQuiet @("-C", $ProjectRoot, "ls-files", "--error-unmatch", $RelPath)).Code -eq 0)
}

# ---------------------------------------------------------------------------
# 1. Multi-Agent Auto-Detection
# ---------------------------------------------------------------------------
$detectedAgents = New-Object System.Collections.Generic.List[string]
$hasClaude = $false
$hasGemini = $false
$hasCursor = $false
$homeDir = if ($env:USERPROFILE) { $env:USERPROFILE } else { $HOME }

if ((Get-Command claude -ErrorAction SilentlyContinue) -or (Test-Path (Join-Path $homeDir ".claude")) -or (Test-Path (Join-Path $ProjectRoot ".claude")) -or (Test-Path (Join-Path $ProjectRoot "CLAUDE.md"))) {
  $detectedAgents.Add("claude-code"); $hasClaude = $true
}
if ((Get-Command codex -ErrorAction SilentlyContinue) -or (Test-Path (Join-Path $homeDir ".codex")) -or (Test-Path (Join-Path $ProjectRoot ".codex"))) {
  $detectedAgents.Add("codex-cli")
}
if ((Get-Command gemini -ErrorAction SilentlyContinue) -or (Test-Path (Join-Path $homeDir ".gemini")) -or (Test-Path (Join-Path $ProjectRoot ".gemini")) -or (Test-Path (Join-Path $ProjectRoot "GEMINI.md"))) {
  $detectedAgents.Add("gemini-cli"); $hasGemini = $true
}
if ((Get-Command cursor -ErrorAction SilentlyContinue) -or (Test-Path (Join-Path $ProjectRoot ".cursor")) -or (Test-Path (Join-Path $ProjectRoot ".cursorrules"))) {
  $detectedAgents.Add("cursor"); $hasCursor = $true
}
if ((Get-Command opencode -ErrorAction SilentlyContinue) -or (Test-Path (Join-Path $homeDir ".config/opencode")) -or (Test-Path (Join-Path $ProjectRoot ".opencode"))) {
  $detectedAgents.Add("opencode")
}
if ((Get-Command freebuff -ErrorAction SilentlyContinue) -or (Get-Command codebuff -ErrorAction SilentlyContinue) -or (Test-Path (Join-Path $ProjectRoot ".codebuff"))) {
  $detectedAgents.Add("freebuff")
}

$linkClaude = $false
if ($ClaudeLink) { $linkClaude = $true }
elseif ($NoClaudeLink) { $linkClaude = $false }
elseif ($hasClaude) { $linkClaude = $true }

$linkGemini = $false
if ($GeminiLink) { $linkGemini = $true }
elseif ($NoGeminiLink) { $linkGemini = $false }
elseif ($hasGemini) { $linkGemini = $true }

$agentSummary = if ($detectedAgents.Count -gt 0) { $detectedAgents -join " " } else { "generic/cross-agent" }
Write-Host ("Agents:   $agentSummary (canonical: .agents/skills/, claude-link: " + ($(if ($linkClaude) { "on" } else { "off" })) + ", gemini-link: " + ($(if ($linkGemini) { "on" } else { "off" })) + ")")

# ---------------------------------------------------------------------------
# 2. Safe Migration of Untracked Legacy v2.1/v2.2 Root Files into .agents/
# ---------------------------------------------------------------------------
foreach ($sub in @(".agents/docs",".agents/roles",".agents/scripts")) {
  New-Item -ItemType Directory -Force -Path (Join-Path $ProjectRoot $sub) | Out-Null
}

function Move-LegacyFile($RelSrc, $RelDst) {
  $src = Join-Path $ProjectRoot $RelSrc
  $dst = Join-Path $ProjectRoot $RelDst
  if ((Test-Path $src) -and (-not (Test-GitTracked $RelSrc))) {
    if (-not (Test-Path $dst)) {
      New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
      Move-Item $src $dst
      Write-Host "MIGRATED:  $RelSrc -> $RelDst"
    } else {
      Remove-Item $src -Force
      Write-Host "CLEANED:   duplicate legacy $RelSrc (kept $RelDst)"
    }
  }
}

foreach ($f in @("PROJECT_DISCOVERY.md","PROJECT_AUDIT.md","PROJECT_BRIEF.md","DESIGN.md","BACKEND.md","GIT.md")) {
  Move-LegacyFile $f ".agents/docs/$f"
}
Move-LegacyFile "STATE.json" ".agents/STATE.json"
foreach ($s in @("refresh-state.sh","update-skills.sh","update-skills.ps1")) {
  Move-LegacyFile "scripts/$s" ".agents/scripts/$s"
}

$legacyRoles = Join-Path $ProjectRoot "agent-roles"
if ((Test-Path $legacyRoles) -and (-not (Test-GitTracked "agent-roles"))) {
  Get-ChildItem $legacyRoles -Filter "*.md" -ErrorAction SilentlyContinue | ForEach-Object {
    $dst = Join-Path $ProjectRoot ".agents/roles/$($_.Name)"
    if (-not (Test-Path $dst)) { Move-Item $_.FullName $dst; Write-Host "MIGRATED:  agent-roles/$($_.Name) -> .agents/roles/$($_.Name)" }
    else { Remove-Item $_.FullName -Force }
  }
  if ((Get-ChildItem $legacyRoles -Force -ErrorAction SilentlyContinue).Count -eq 0) { Remove-Item $legacyRoles -Force }
}

$legacyHooks = Join-Path $ProjectRoot ".githooks"
if ((Test-Path $legacyHooks) -and (-not (Test-GitTracked ".githooks"))) {
  Remove-Item (Join-Path $legacyHooks "pre-commit"),(Join-Path $legacyHooks "post-commit") -Force -ErrorAction SilentlyContinue
  if ((Get-ChildItem $legacyHooks -Force -ErrorAction SilentlyContinue).Count -eq 0) {
    Remove-Item $legacyHooks -Force
    Write-Host "CLEANED:   legacy .githooks/ (replaced by .agents/githooks/)"
  }
}

# ---------------------------------------------------------------------------
# 3. Strictly-Local Workspace Layout
# ---------------------------------------------------------------------------
function Copy-Missing($Source, $Destination) {
  if (Test-Path $Destination) {
    Write-Host "PRESERVED: $Destination"
  } else {
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Destination) | Out-Null
    Copy-Item $Source $Destination
    Write-Host "CREATED:   $Destination"
  }
}

foreach ($name in @("PROJECT_DISCOVERY.md","PROJECT_AUDIT.md","PROJECT_BRIEF.md","DESIGN.md","BACKEND.md","GIT.md","CONTEXT_TEMPLATE.md")) {
  Copy-Missing (Join-Path $PackageDir "templates/$name") (Join-Path $ProjectRoot ".agents/docs/$name")
}
Copy-Missing (Join-Path $PackageDir "templates/STATE.json") (Join-Path $ProjectRoot ".agents/STATE.json")

Get-ChildItem (Join-Path $PackageDir "agent-roles") -Filter "*.md" | ForEach-Object {
  Copy-Missing $_.FullName (Join-Path $ProjectRoot ".agents/roles/$($_.Name)")
}

foreach ($s in @("refresh-state.sh","update-skills.sh","update-skills.ps1","uninstall.sh","uninstall.ps1")) {
  $sp = Join-Path $PackageDir "scripts/$s"
  if (Test-Path $sp) { Copy-Missing $sp (Join-Path $ProjectRoot ".agents/scripts/$s") }
}

# Organization-safe AGENTS.md & Cursor pointer
$agentsTracked = Test-GitTracked "AGENTS.md"
$createdCursorPointer = $false
$targetAgentsFile = $null

if ($agentsTracked) {
  Write-Host "ORG-SAFE:  Tracked AGENTS.md preserved untouched (zero git diff)."
  $targetAgentsFile = Join-Path $ProjectRoot ".agents/LOCAL_AGENTS.md"
  Copy-Missing (Join-Path $PackageDir "templates/AGENTS.md") $targetAgentsFile
} else {
  $agentsPath = Join-Path $ProjectRoot "AGENTS.md"
  $targetAgentsFile = $agentsPath
  $preExisted = Test-Path $agentsPath
  Copy-Missing (Join-Path $PackageDir "templates/AGENTS.md") $agentsPath
  if (-not $preExisted) {
    New-Item -ItemType File -Force -Path (Join-Path $ProjectRoot ".agents/.local-agents-md") | Out-Null
  } else {
    $content = Get-Content $agentsPath -Raw
    if ($content -notmatch "BEGIN INSTALLED SKILLS") {
      $block = @'

<!-- BEGIN CONTEXT-EFFICIENT AGENT SYSTEM -->
## Strictly local project documentation (Git & code are truth, docs are claims)
1. Start every new chat by reading `.agents/RECENT_STATE.md` and `.agents/STATE.json`. Never stage or commit `.agents/`.
2. Automatically load every matching `SKILL.md` from the Installed Skills table below before writing code and declare `Active skills: [...]`.
3. When asked to "update everything", sweep all surfaces (code, pages, modals, onboarding, UI copy/metadata, docs, tests).
4. Follow `.agents/docs/GIT.md` for "commit, push, and bump" workflows.

## Installed Skills (Auto-Generated)

<!-- BEGIN INSTALLED SKILLS -->
<!-- END INSTALLED SKILLS -->
<!-- END CONTEXT-EFFICIENT AGENT SYSTEM -->
'@
      Add-Content -Path $agentsPath -Value $block
      Write-Host "UPDATED:   appended local routing & skill manifest block to untracked AGENTS.md"
    }
  }
}

if ($hasCursor) {
  $cursorRule = Join-Path $ProjectRoot ".cursor/rules/local-agents.mdc"
  if (-not (Test-Path $cursorRule)) {
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $cursorRule) | Out-Null
    $agentsRef = if ($agentsTracked) { ".agents/LOCAL_AGENTS.md" } else { "AGENTS.md" }
    Set-Content -Path $cursorRule -Encoding UTF8 -Value @"
---
description: Strictly local personal agent skill auto-loader (excluded from Git)
alwaysApply: true
---
Read `.agents/RECENT_STATE.md`, `.agents/STATE.json`, and `$agentsRef` at session start.
Automatically load every matching `SKILL.md` listed in the Installed Skills table of `$agentsRef` before writing code and declare `Active skills: [...]`.
Follow Full-Scope Mode when asked to "update everything" and `.agents/docs/GIT.md` for "commit, push, and bump".
Never stage, commit, or push `.agents/`, `.claude/skills/`, `.gemini/skills/`, or `.cursor/rules/local-agents.mdc`.
"@
    $createdCursorPointer = $true
    Write-Host "CREATED:   .cursor/rules/local-agents.mdc (local-only Cursor auto-loader)"
  }
}

# ---------------------------------------------------------------------------
# 4. Strictly Local Git Excludes (.git/info/exclude — NEVER touches .gitignore)
# ---------------------------------------------------------------------------
if ($isGit) {
  $excludeRel = (Invoke-GitQuiet @("-C", $ProjectRoot, "rev-parse", "--git-path", "info/exclude")).Output
  $exclude = if ([System.IO.Path]::IsPathRooted($excludeRel)) { $excludeRel } else { Join-Path $ProjectRoot $excludeRel }
  New-Item -ItemType Directory -Force -Path (Split-Path -Parent $exclude) | Out-Null
  if (-not (Test-Path $exclude)) { New-Item -ItemType File -Path $exclude | Out-Null }

  $patterns = New-Object System.Collections.Generic.List[string]
  $patterns.Add("/.agents/")
  $patterns.Add("/agentkit-*.zip")
  $patterns.Add("/context-efficient-agent-project-system-*.zip")
  if ($linkClaude) { $patterns.Add("/.claude/skills/") }
  if ($linkGemini) { $patterns.Add("/.gemini/skills/") }
  if (-not $agentsTracked) { $patterns.Add("/AGENTS.md") }
  if ($createdCursorPointer -or (Test-Path (Join-Path $ProjectRoot ".cursor/rules/local-agents.mdc"))) {
    $patterns.Add("/.cursor/rules/local-agents.mdc")
  }

  foreach ($pattern in $patterns) {
    if (-not (Select-String -Path $exclude -SimpleMatch -Quiet -Pattern $pattern)) { Add-Content $exclude $pattern }
  }
  Write-Host "LOCAL-ONLY: Updated .git/info/exclude (org .gitignore untouched)."
} else {
  Write-Host "INFO: No Git repository detected; no Git excludes changed."
}

# ---------------------------------------------------------------------------
# 5. Organization-Safe Git Hooks (.agents/githooks/)
# ---------------------------------------------------------------------------
if (-not $NoGitHooks) {
  foreach ($hk in @("post-commit","pre-commit","pre-push")) {
    Copy-Missing (Join-Path $PackageDir "githooks/$hk") (Join-Path $ProjectRoot ".agents/githooks/$hk")
  }
  if ($isGit) {
    $curr = (Invoke-GitQuiet @("-C", $ProjectRoot, "config", "--local", "--get", "core.hooksPath")).Output
    if (-not $curr -or $curr -eq ".agents/githooks" -or $curr -eq ".githooks") {
      Invoke-GitQuiet @("-C", $ProjectRoot, "config", "--local", "core.hooksPath", ".agents/githooks") | Out-Null
      Write-Host "GIT HOOKS: Enabled local core.hooksPath = .agents/githooks (pre-commit + pre-push anti-leak active)"
    } else {
      Write-Host "ORG-SAFE:  Existing team core.hooksPath ($curr) preserved untouched."
    }
  }
}

# ---------------------------------------------------------------------------
# 6. Auto-Seed .agents/STATE.json (HEAD SHA, branch, verify_commands)
# ---------------------------------------------------------------------------
$nowUtc = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
$statePath = Join-Path $ProjectRoot ".agents/STATE.json"
if (Test-Path $statePath) {
  try {
    $stateObj = Get-Content $statePath -Raw | ConvertFrom-Json
    $changed = $false
    if (-not $stateObj.last_verified_commit -and $isGit) {
      $sha = (Invoke-GitQuiet @("-C", $ProjectRoot, "rev-parse", "--short", "HEAD")).Output
      $br = (Invoke-GitQuiet @("-C", $ProjectRoot, "rev-parse", "--abbrev-ref", "HEAD")).Output
      if ($sha) { $stateObj.last_verified_commit = $sha; $stateObj.last_verified_at = $nowUtc; $changed = $true }
      if ($br -and -not $stateObj.branch) { $stateObj.branch = $br; $changed = $true }
    }
    if (-not $stateObj.verify_commands -or $stateObj.verify_commands.Count -eq 0) {
      $cmds = New-Object System.Collections.Generic.List[string]
      $pkgJsonPath = Join-Path $ProjectRoot "package.json"
      if (Test-Path $pkgJsonPath) {
        try {
          $pj = Get-Content $pkgJsonPath -Raw | ConvertFrom-Json
          $pm = if (Test-Path (Join-Path $ProjectRoot "pnpm-lock.yaml")) { "pnpm" } elseif (Test-Path (Join-Path $ProjectRoot "yarn.lock")) { "yarn" } elseif ((Test-Path (Join-Path $ProjectRoot "bun.lockb")) -or (Test-Path (Join-Path $ProjectRoot "bun.lock"))) { "bun" } else { "npm" }
          $run = if ($pm -eq "npm") { "npm run" } else { $pm }
          foreach ($k in @("typecheck","lint","test","build")) {
            if ($pj.scripts -and ($pj.scripts.PSObject.Properties.Name -contains $k)) { $cmds.Add("$run $k") }
          }
        } catch {}
      }
      if (Test-Path (Join-Path $ProjectRoot "pubspec.yaml")) { $cmds.Add("flutter analyze"); $cmds.Add("flutter test") }
      if ((Test-Path (Join-Path $ProjectRoot "build.gradle")) -or (Test-Path (Join-Path $ProjectRoot "build.gradle.kts"))) { $cmds.Add("./gradlew test") }
      if ((Test-Path (Join-Path $ProjectRoot "pyproject.toml")) -or (Test-Path (Join-Path $ProjectRoot "requirements.txt"))) { $cmds.Add("pytest") }
      if (Test-Path (Join-Path $ProjectRoot "go.mod")) { $cmds.Add("go test ./...") }
      if (Test-Path (Join-Path $ProjectRoot "Cargo.toml")) { $cmds.Add("cargo test") }
      if ($cmds.Count -gt 0) { $stateObj.verify_commands = @($cmds); $changed = $true }
    }
    if ($changed) {
      ($stateObj | ConvertTo-Json -Depth 4) | Set-Content -Path $statePath -Encoding UTF8
      Write-Host "SEEDED:    .agents/STATE.json (commit=$($stateObj.last_verified_commit), verify_commands=$($stateObj.verify_commands.Count))"
    }
  } catch {}
}

if (Get-Command bash -ErrorAction SilentlyContinue) {
  $prevPref = $ErrorActionPreference; $ErrorActionPreference = "Continue"
  & bash (Join-Path $ProjectRoot ".agents/scripts/refresh-state.sh") $ProjectRoot
  $ErrorActionPreference = $prevPref
} else {
  $outFile = Join-Path $ProjectRoot ".agents/RECENT_STATE.md"
  $branch = if ($isGit) { (Invoke-GitQuiet @("-C", $ProjectRoot, "rev-parse", "--abbrev-ref", "HEAD")).Output } else { "no-git" }
  $sha = if ($isGit) { (Invoke-GitQuiet @("-C", $ProjectRoot, "rev-parse", "--short", "HEAD")).Output } else { "no-git" }
  if (-not $branch) { $branch = "no-git" }; if (-not $sha) { $sha = "no-commits" }
  Set-Content -Path $outFile -Encoding UTF8 -Value "# Auto-Generated Repo State (Strictly Local)`n- **Generated (UTC)**: $nowUtc`n- **Branch**: ``$branch```n- **HEAD**: ``$sha``"
  Write-Host "STATE REFRESHED: .agents/RECENT_STATE.md"
}

# ---------------------------------------------------------------------------
# 7. Framework-Aware Skill Cherry-Picking (Lean 2026 Stack)
# ---------------------------------------------------------------------------
$profileList = New-Object System.Collections.Generic.List[string]
foreach ($p in ($Profiles -split ",")) {
  $clean = $p.Trim().ToLower()
  if ($clean -and -not $profileList.Contains($clean)) { $profileList.Add($clean) }
}

$selectedSkills = New-Object System.Collections.Generic.List[string]
function Add-Skill($s) { if ($s -and -not $selectedSkills.Contains($s)) { $selectedSkills.Add($s) } }

$ignoreDirs = @("node_modules",".git","dist","build",".next",".nuxt","out","target",".venv","venv","vendor",".agents",".claude",".gemini",".githooks","Pods","DerivedData",".dart_tool")
function Find-ProjectFiles([int]$MaxDepth = 3) {
  $results = New-Object System.Collections.Generic.List[System.IO.FileSystemInfo]
  $queue = New-Object System.Collections.Generic.Queue[object]
  $queue.Enqueue(@{ Path = $ProjectRoot; Depth = 0 })
  while ($queue.Count -gt 0) {
    $curr = $queue.Dequeue()
    $entries = Get-ChildItem -LiteralPath $curr.Path -Force -ErrorAction SilentlyContinue
    foreach ($e in $entries) {
      if ($e.PSIsContainer) {
        if ($ignoreDirs -contains $e.Name) { continue }
        $results.Add($e)
        if ($curr.Depth -lt $MaxDepth) {
          $queue.Enqueue(@{ Path = $e.FullName; Depth = ($curr.Depth + 1) })
        }
      } else {
        $results.Add($e)
      }
    }
  }
  return $results
}

$isFlutter = $false
$isExpoRn = $false
$isCapacitorTauri = $false
$hasWebReact = $false
$hasVue = $false
$hasWebUi = $false
$hasSupabase = $false
$hasBackend = $false
$hasNativeAndroid = $false
$hasNativeIos = $false
$detectedStacks = New-Object System.Collections.Generic.List[string]

if (-not $NoAutoDetect -and -not $profileList.Contains("none")) {
  $allEntries = Find-ProjectFiles 3

  if ($allEntries | Where-Object { -not $_.PSIsContainer -and $_.Name -eq "pubspec.yaml" } | Select-Object -First 1) {
    $isFlutter = $true; $detectedStacks.Add("flutter")
  }

  foreach ($pkgFile in ($allEntries | Where-Object { -not $_.PSIsContainer -and $_.Name -eq "package.json" })) {
    $pkg = (Get-Content $pkgFile.FullName -Raw -ErrorAction SilentlyContinue)
    if (-not $pkg) { continue }
    $pkg = $pkg.ToLower()
    if ($pkg.Contains('"expo"') -or $pkg.Contains('"react-native"')) { $isExpoRn = $true }
    if ($pkg.Contains('"@capacitor/') -or $pkg.Contains('"@tauri-apps/')) { $isCapacitorTauri = $true }
    if ($pkg.Contains('"react-dom"') -or $pkg.Contains('"next"')) { $hasWebReact = $true; $hasWebUi = $true }
    if ($pkg.Contains('"vue"') -or $pkg.Contains('"nuxt"')) { $hasVue = $true; $hasWebUi = $true }
    if ($pkg.Contains('"vite"') -or $pkg.Contains('"svelte"') -or $pkg.Contains('"astro"') -or $pkg.Contains('"@angular/core"')) { $hasWebUi = $true }
    if ($pkg.Contains('"tailwindcss"') -and -not $isExpoRn) { $hasWebUi = $true }
    if ($pkg.Contains('@supabase/')) { $hasSupabase = $true; $hasBackend = $true }
    if ($pkg.Contains('"express"') -or $pkg.Contains('"fastify"') -or $pkg.Contains('"@nestjs/') -or $pkg.Contains('"prisma"') -or $pkg.Contains('"drizzle-orm"') -or $pkg.Contains('"next-auth"') -or $pkg.Contains('"@auth/') -or $pkg.Contains('"@clerk/') -or $pkg.Contains('"firebase"') -or $pkg.Contains('"mongoose"') -or $pkg.Contains('"pg"') -or $pkg.Contains('"jsonwebtoken"')) {
      $hasBackend = $true
    }
  }

  if (-not $isFlutter -and -not $isExpoRn) {
    if ($allEntries | Where-Object { -not $_.PSIsContainer -and $_.Name -eq "index.html" } | Select-Object -First 1) { $hasWebUi = $true }
  }
  if ($allEntries | Where-Object { $_.PSIsContainer -and $_.Name -eq "supabase" } | Select-Object -First 1) { $hasSupabase = $true; $hasBackend = $true }

  if (-not $isFlutter -and -not $isExpoRn -and -not $isCapacitorTauri) {
    if ($allEntries | Where-Object { -not $_.PSIsContainer -and ($_.Name -eq "build.gradle" -or $_.Name -eq "build.gradle.kts" -or $_.Name -eq "settings.gradle.kts") } | Select-Object -First 1) {
      $hasNativeAndroid = $true; $detectedStacks.Add("android")
    }
    if ($allEntries | Where-Object { $_.Name -eq "Package.swift" -or $_.Name -like "*.xcodeproj" -or $_.Name -like "*.xcworkspace" } | Select-Object -First 1) {
      $hasNativeIos = $true; $detectedStacks.Add("ios")
    }
  }

  if ($allEntries | Where-Object { -not $_.PSIsContainer -and (@("requirements.txt","pyproject.toml","go.mod","Cargo.toml","Gemfile","composer.json","pom.xml") -contains $_.Name) } | Select-Object -First 1) {
    $hasBackend = $true
  }

  if ($isExpoRn) { $detectedStacks.Add("expo/react-native") }
  if ($hasWebReact) { $detectedStacks.Add("react/next") }
  if ($hasVue) { $detectedStacks.Add("vue") }
  if ($hasWebUi -and -not $hasWebReact -and -not $hasVue) { $detectedStacks.Add("web") }
  if ($hasSupabase) { $detectedStacks.Add("supabase") }
  if ($hasBackend -and -not $hasSupabase) { $detectedStacks.Add("backend") }

  if ($hasWebReact) { Add-Skill "react-best-practices" }
  if ($hasWebUi) {
    Add-Skill "frontend-design"
    Add-Skill "web-design-guidelines"
    Add-Skill "agent-browser"
  }
  if ($hasVue) { Add-Skill "antfu-skills" }
  if ($isExpoRn) {
    Add-Skill "expo-skills"
    Add-Skill "react-native-skills"
    Add-Skill "frontend-design"
  }
  if ($isFlutter) { Add-Skill "frontend-design" }
  if ($hasNativeAndroid) { Add-Skill "android-skills" }
  if ($hasNativeIos) { Add-Skill "swiftui-agent-skill" }
  if ($hasSupabase) { Add-Skill "supabase"; Add-Skill "supabase-postgres-best-practices" }
  if ($hasBackend) { Add-Skill "differential-review" }
}

foreach ($p in $profileList) {
  switch ($p) {
    "none" {}
    "core" {
      Add-Skill "verification-before-completion"
      Add-Skill "planning-with-files"
      Add-Skill "tdd"
      Add-Skill "grill-me"
      Add-Skill "find-skills"
    }
    "web" {
      Add-Skill "frontend-design"
      Add-Skill "web-design-guidelines"
      Add-Skill "agent-browser"
      if ($NoAutoDetect -or $hasWebReact) { Add-Skill "react-best-practices" }
    }
    "react" { Add-Skill "react-best-practices" }
    "vue" { Add-Skill "antfu-skills" }
    "android" { Add-Skill "android-skills" }
    "ios" { Add-Skill "swiftui-agent-skill" }
    "expo" { Add-Skill "expo-skills"; Add-Skill "react-native-skills" }
    "supabase" { Add-Skill "supabase"; Add-Skill "supabase-postgres-best-practices" }
    "security" { Add-Skill "differential-review" }
    default { Write-Warning "Unknown profile '$p' ignored." }
  }
}

Write-Host ("Stacks:   " + ($(if ($detectedStacks.Count -gt 0) { $detectedStacks -join " " } else { "core-only" })))
Write-Host ("Skills:   " + ($(if ($selectedSkills.Count -gt 0) { $selectedSkills -join " " } else { "none" })))

# ---------------------------------------------------------------------------
# 8. Fresh-First, Bundled-Fallback Skill Installer (ONLY cherry-picked skills)
# ---------------------------------------------------------------------------
function Link-ForHarness($SkillName, $HarnessRelDir) {
  $target = Join-Path $ProjectRoot ".agents/skills/$SkillName"
  if (-not (Test-Path (Join-Path $target "SKILL.md"))) { return }
  $harnessDir = Join-Path $ProjectRoot $HarnessRelDir
  New-Item -ItemType Directory -Force -Path $harnessDir | Out-Null
  $linkPath = Join-Path $harnessDir $SkillName
  if (Test-Path $linkPath) { return }
  try {
    New-Item -ItemType SymbolicLink -Path $linkPath -Target $target -ErrorAction Stop | Out-Null
    Write-Host "LINKED:    $HarnessRelDir/$SkillName -> .agents/skills/$SkillName"
  } catch {
    Copy-Item $target $linkPath -Recurse
    Write-Host "COPIED:    $HarnessRelDir/$SkillName (symlink unavailable without admin/dev mode)"
  }
}

function Link-ForAllHarnesses($SkillName) {
  if ($linkClaude) { Link-ForHarness $SkillName ".claude/skills" }
  if ($linkGemini) { Link-ForHarness $SkillName ".gemini/skills" }
}

$bundleManifest = @{}
$bundleManifestPath = Join-Path $PackageDir "bundled-skills/.bundle-manifest.json"
if (Test-Path $bundleManifestPath) {
  try {
    $parsed = Get-Content $bundleManifestPath -Raw | ConvertFrom-Json
    foreach ($prop in $parsed.PSObject.Properties) { $bundleManifest[$prop.Name] = $prop.Value }
  } catch {}
}

$manifestEntries = @()
$temp = Join-Path ([System.IO.Path]::GetTempPath()) ("agent-skills-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $temp | Out-Null
$clones = @{}
$failedRepos = @{}

function Install-Skill($Repo, $Subpath, $Hint, $SkillName) {
  $dest = Join-Path $ProjectRoot ".agents/skills/$SkillName"
  $bundledSrc = Join-Path $PackageDir "bundled-skills/$SkillName"

  if ((Test-Path (Join-Path $dest "SKILL.md")) -and (-not $Update)) {
    Write-Host "SKILL PRESERVED: .agents/skills/$SkillName"
    Link-ForAllHarnesses $SkillName
    $script:manifestEntries += [PSCustomObject]@{ name=$SkillName; repo=$Repo; subpath=$Subpath; source="preserved"; commit="existing"; installed_at=$nowUtc }
    return
  }

  $sourceDir = $null
  $installedFrom = ""
  $sha = "unknown"

  if (-not $Offline -and $hasGit -and (-not $failedRepos.ContainsKey($Repo))) {
    if (-not $clones.ContainsKey($Repo)) {
      $cdir = Join-Path $temp ([guid]::NewGuid().ToString("N"))
      $res = Invoke-GitQuiet @("clone", "--depth", "1", $Repo, $cdir)
      if ($res.Code -eq 0 -and (Test-Path (Join-Path $cdir ".git"))) { $clones[$Repo] = $cdir } else { $failedRepos[$Repo] = $true }
    }
    if ($clones.ContainsKey($Repo)) {
      $clone = $clones[$Repo]
      $sha = (Invoke-GitQuiet @("-C", $clone, "rev-parse", "--short", "HEAD")).Output
      if (-not $sha) { $sha = "unknown" }
      if ($Subpath -and $Subpath -ne "." -and (Test-Path (Join-Path $clone "$Subpath/SKILL.md"))) { $sourceDir = Join-Path $clone $Subpath }
      elseif ($Subpath -eq "." -and (Test-Path (Join-Path $clone "SKILL.md"))) { $sourceDir = $clone }
      else {
        $match = Get-ChildItem $clone -Filter "SKILL.md" -Recurse -File | Where-Object { (Get-Content $_.FullName -Raw).ToLower().Contains($Hint) } | Select-Object -First 1
        if (-not $match -and (Test-Path (Join-Path $clone "SKILL.md"))) { $match = Get-Item (Join-Path $clone "SKILL.md") }
        if ($match) { $sourceDir = $match.Directory.FullName }
      }
      if ($sourceDir) { $installedFrom = "upstream" }
    }
  }

  if (-not $sourceDir -and (Test-Path (Join-Path $bundledSrc "SKILL.md"))) {
    $sourceDir = $bundledSrc
    $installedFrom = "bundled"
    $sha = if ($bundleManifest.ContainsKey($SkillName)) { $bundleManifest[$SkillName].commit } else { "bundled" }
  }

  if (-not $sourceDir) { Write-Warning "Could not install $SkillName."; return }

  if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
  New-Item -ItemType Directory -Force -Path $dest | Out-Null
  Get-ChildItem $sourceDir -Force | Where-Object { $_.Name -ne ".git" } | ForEach-Object { Copy-Item $_.FullName -Destination $dest -Recurse -Force }

  if (Test-Path (Join-Path $dest "SKILL.md")) {
    Write-Host "SKILL INSTALLED: .agents/skills/$SkillName ($installedFrom @ $sha)"
    $scripts = Get-ChildItem $dest -Recurse -File -Include *.sh,*.ps1,*.py,*.js,*.ts,*.exe,*.dll -ErrorAction SilentlyContinue
    if ($scripts) { Write-Warning "AUDIT WARN: $SkillName contains scripts/binaries — inspect before trusting." }
    Link-ForAllHarnesses $SkillName
    $script:manifestEntries += [PSCustomObject]@{ name=$SkillName; repo=$Repo; subpath=$Subpath; source=$installedFrom; commit=$sha; installed_at=$nowUtc }
  } else {
    Write-Warning "Skill verification failed: $SkillName"
  }
}

$skillCatalog = @{
  "verification-before-completion"   = @("https://github.com/obra/superpowers.git", "skills/verification-before-completion", "verification-before-completion")
  "planning-with-files"              = @("https://github.com/OthmanAdi/planning-with-files.git", ".agents/skills/planning-with-files", "planning-with-files")
  "tdd"                              = @("https://github.com/mattpocock/skills.git", "skills/engineering/tdd", "red-green")
  "grill-me"                         = @("https://github.com/mattpocock/skills.git", "skills/productivity/grill-me", "grill-me")
  "find-skills"                      = @("https://github.com/vercel-labs/skills.git", "skills/find-skills", "find-skills")
  "frontend-design"                  = @("https://github.com/anthropics/skills.git", "skills/frontend-design", "frontend-design")
  "web-design-guidelines"            = @("https://github.com/vercel-labs/agent-skills.git", "skills/web-design-guidelines", "web-design-guidelines")
  "agent-browser"                    = @("https://github.com/vercel-labs/agent-browser.git", "skills/agent-browser", "agent-browser")
  "react-best-practices"             = @("https://github.com/vercel-labs/agent-skills.git", "skills/react-best-practices", "react-best-practices")
  "antfu-skills"                     = @("https://github.com/antfu/skills.git", "skills/vue", "vue")
  "android-skills"                   = @("https://github.com/android/skills.git", "jetpack-compose/jetpack-compose-performance", "compose")
  "swiftui-agent-skill"              = @("https://github.com/twostraws/swiftui-agent-skill.git", "swiftui-pro", "swiftui")
  "expo-skills"                      = @("https://github.com/expo/skills.git", "plugins/expo/skills/expo-overview", "expo")
  "react-native-skills"              = @("https://github.com/vercel-labs/agent-skills.git", "skills/react-native-skills", "react-native")
  "supabase"                         = @("https://github.com/supabase/agent-skills.git", "skills/supabase", "supabase")
  "supabase-postgres-best-practices" = @("https://github.com/supabase/agent-skills.git", "skills/supabase-postgres-best-practices", "postgres")
  "differential-review"              = @("https://github.com/trailofbits/skills.git", "plugins/differential-review/skills/differential-review", "differential-review")
}

try {
  foreach ($s in $selectedSkills) {
    if ($skillCatalog.ContainsKey($s)) {
      $spec = $skillCatalog[$s]
      Install-Skill $spec[0] $spec[1] $spec[2] $s
    }
  }
} finally {
  Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue
}

# Optional prune of unselected skills
$skillsDir = Join-Path $ProjectRoot ".agents/skills"
$unselectedExtras = New-Object System.Collections.Generic.List[string]
if (Test-Path $skillsDir) {
  Get-ChildItem $skillsDir -Directory | ForEach-Object {
    if (-not $selectedSkills.Contains($_.Name)) {
      if ($Prune) {
        Remove-Item $_.FullName -Recurse -Force
        foreach ($hd in @(".claude/skills",".gemini/skills")) {
          $extra = Join-Path $ProjectRoot "$hd/$($_.Name)"
          if (Test-Path $extra) { Remove-Item $extra -Recurse -Force -ErrorAction SilentlyContinue }
        }
        Write-Host "PRUNED:    .agents/skills/$($_.Name) (not needed for this stack)"
      } else {
        $unselectedExtras.Add($_.Name)
      }
    }
  }
}
if ($unselectedExtras.Count -gt 0) {
  Write-Host ("INFO:      Extra unselected skills still in .agents/skills/: " + ($unselectedExtras -join " "))
  Write-Host "           Re-run with -Prune to remove them."
}

if ($manifestEntries.Count -gt 0) {
  $manifestPath = Join-Path $ProjectRoot ".agents/skills/.installed-manifest.json"
  New-Item -ItemType Directory -Force -Path (Split-Path -Parent $manifestPath) | Out-Null
  (@{ installed_skills = $manifestEntries } | ConvertTo-Json -Depth 4) | Set-Content -Path $manifestPath -Encoding UTF8
  Write-Host "MANIFEST:  .agents/skills/.installed-manifest.json"
}

# ---------------------------------------------------------------------------
# 9. Auto-Inject Installed Skills Manifest into AGENTS.md / LOCAL_AGENTS.md
# ---------------------------------------------------------------------------
$skillTriggers = @{
  "verification-before-completion"   = "ALWAYS before claiming any task, build, lint, or test passes"
  "planning-with-files"              = "Multi-file features, refactors, or 'update everything' sweeps (tracks checklist in files)"
  "tdd"                              = "Implementing new behavior, bug fixes, or refactors with red-green-refactor tests"
  "grill-me"                         = "Unclear requirements, architecture decisions, or pre-build discovery interviews"
  "find-skills"                      = "When a niche framework/tool needs an on-demand skill not yet installed"
  "frontend-design"                  = "Creating or redesigning UI pages, components, typography, and visual direction"
  "web-design-guidelines"            = "Reviewing UI code for UX, accessibility, and Web Interface Guidelines compliance"
  "agent-browser"                    = "Opening the running web app in a browser to verify flows, DOM, console logs, and UI"
  "react-best-practices"             = "React / Next.js components, RSC boundaries, hooks, rendering, and bundle performance"
  "antfu-skills"                     = "Vue / Nuxt components, composables, and script-setup patterns"
  "android-skills"                   = "Android Jetpack Compose UI, state stability, and performance"
  "swiftui-agent-skill"              = "iOS / macOS SwiftUI views, navigation, and performance"
  "expo-skills"                      = "Expo routing, EAS builds, native config, and project workflows"
  "react-native-skills"              = "React Native lists, navigation, animations, and native UI"
  "supabase"                         = "Supabase auth, RLS, edge functions, storage, and client queries"
  "supabase-postgres-best-practices" = "PostgreSQL schema design, indexes, queries, and RLS performance"
  "differential-review"              = "Security-sensitive diffs, auth, API routes, and pre-merge reviews"
}

if ($targetAgentsFile -and (Test-Path $targetAgentsFile)) {
  $rawAgents = Get-Content $targetAgentsFile -Raw
  if ($rawAgents -match "<!-- BEGIN INSTALLED SKILLS -->") {
    $rows = New-Object System.Collections.Generic.List[string]
    $rows.Add("<!-- BEGIN INSTALLED SKILLS -->")
    $rows.Add('> **AUTO-LOAD RULE**: Before editing code, load EVERY matching `SKILL.md` below and state `Active skills: [...]` in your response.')
    $rows.Add("")
    $rows.Add("| Skill | Load Path | Mandatory Auto-Trigger |")
    $rows.Add("|---|---|---|")
    if (Test-Path $skillsDir) {
      Get-ChildItem $skillsDir -Directory | Sort-Object Name | ForEach-Object {
        if (Test-Path (Join-Path $_.FullName "SKILL.md")) {
          $sn = $_.Name
          $trig = if ($skillTriggers.ContainsKey($sn)) { $skillTriggers[$sn] } else { "Auto-load whenever the task matches this skill's domain" }
          $rows.Add("| ``$sn`` | ``.agents/skills/$sn/SKILL.md`` | $trig |")
        }
      }
    }
    $rows.Add("<!-- END INSTALLED SKILLS -->")
    $replacement = ($rows -join "`n")
    $updated = [regex]::Replace($rawAgents, "<!-- BEGIN INSTALLED SKILLS -->[\s\S]*?<!-- END INSTALLED SKILLS -->", [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $replacement })
    Set-Content -Path $targetAgentsFile -Encoding UTF8 -Value $updated
    Write-Host "INJECTED:  Auto-generated Installed Skills table into $targetAgentsFile"
  }
}

# ---------------------------------------------------------------------------
# 10. Hard Verification Gate + Org-Repo Git Cleanliness Check
# ---------------------------------------------------------------------------
Write-Host "`nVerification:"
foreach ($f in @(".agents/STATE.json",".agents/RECENT_STATE.md",".agents/scripts/refresh-state.sh",".agents/scripts/update-skills.ps1",".agents/scripts/uninstall.ps1")) {
  $path = Join-Path $ProjectRoot $f
  if (Test-Path $path) { Write-Host "OK $f" } else { Write-Warning "MISSING $f" }
}

$skillCount = 0
if (Test-Path $skillsDir) {
  Get-ChildItem $skillsDir -Directory | Sort-Object Name | ForEach-Object {
    if (Test-Path (Join-Path $_.FullName "SKILL.md")) {
      Write-Host "OK .agents/skills/$($_.Name)/SKILL.md"
      $skillCount++
    }
  }
}

if (-not $profileList.Contains("none") -and $skillCount -eq 0) {
  Write-Error "Verification failed — zero skills were installed under .agents/skills/."
  exit 1
}

if ($isGit) {
  $leak = (Invoke-GitQuiet @("-C", $ProjectRoot, "status", "--porcelain", "--", ".agents", ".claude/skills", ".gemini/skills", ".cursor/rules/local-agents.mdc", "AGENTS.md")).Output
  if ($leak) {
    Write-Warning "Git sees local agent files in status:`n$leak"
  } else {
    Write-Host "ORG-SAFE CHECK: PASS (0 local agent files visible to Git)"
  }
}

Write-Host "Done ($skillCount skills verified). All files isolated strictly locally."
