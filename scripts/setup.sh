#!/usr/bin/env bash
set -euo pipefail

PACKAGE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_ROOT="$PWD"
PROFILES="core"
AUTO_DETECT=1
WITH_GIT_HOOKS=1
OFFLINE=0
UPDATE_EXISTING=0
PRUNE_UNSELECTED=0
CLAUDE_LINK_MODE="auto" # auto | force | none
GEMINI_LINK_MODE="auto" # auto | force | none
CLONE_TIMEOUT=15

usage() {
  cat <<'USAGE_EOF'
Usage: bash scripts/setup.sh [options]
  --project <dir>       Target project root (default: current directory)
  --profiles <list>     Comma-separated profiles (default: core + auto-detected)
                        Available: core,web,react,vue,android,ios,expo,supabase,security,none
  --auto                Enable framework-aware stack auto-detection (ON by default)
  --no-auto             Disable stack auto-detection (install only --profiles)
  --prune               Remove previously installed skills in .agents/skills/ not matched by current stack
  --with-git-hooks      Install .agents/githooks/ anti-leak + pre-push + auto-state hooks (ON by default)
  --no-git-hooks        Skip installing Git hooks
  --update              Refresh already-installed skills from upstream GitHub
  --offline             Install instantaneously from bundled-skills/ without contacting GitHub
  --claude-link         Force creating .claude/skills/ compatibility links
  --no-claude-link      Never create .claude/skills/ links (even if Claude Code is detected)
  --gemini-link         Force creating .gemini/skills/ compatibility links
  --no-gemini-link      Never create .gemini/skills/ links (even if Gemini CLI is detected)
  -h, --help            Show this help
USAGE_EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --project) PROJECT_ROOT="$2"; shift 2 ;;
    --profiles) PROFILES="$2"; shift 2 ;;
    --auto) AUTO_DETECT=1; shift ;;
    --no-auto) AUTO_DETECT=0; shift ;;
    --prune) PRUNE_UNSELECTED=1; shift ;;
    --with-git-hooks) WITH_GIT_HOOKS=1; shift ;;
    --no-git-hooks) WITH_GIT_HOOKS=0; shift ;;
    --update) UPDATE_EXISTING=1; shift ;;
    --offline) OFFLINE=1; shift ;;
    --claude-link) CLAUDE_LINK_MODE="force"; shift ;;
    --no-claude-link) CLAUDE_LINK_MODE="none"; shift ;;
    --gemini-link) GEMINI_LINK_MODE="force"; shift ;;
    --no-gemini-link) GEMINI_LINK_MODE="none"; shift ;;
    -h|--help) usage; exit 0 ;;
    *)
      if [[ -d "$1" ]]; then PROJECT_ROOT="$1"; shift
      else echo "ERROR: Unknown argument: $1" >&2; usage; exit 1; fi
      ;;
  esac
done

if [[ ! -d "$PROJECT_ROOT" ]]; then
  echo "ERROR: project root does not exist: $PROJECT_ROOT" >&2
  exit 1
fi
PROJECT_ROOT="$(cd "$PROJECT_ROOT" && pwd)"

echo "Package:  $PACKAGE_DIR"
echo "Project:  $PROJECT_ROOT (AgentKit v2.5.0 — Lean 2026 Stack · strictly local / org-safe)"

IS_GIT=0
if git -C "$PROJECT_ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  IS_GIT=1
fi

is_tracked() {
  local rel="$1"
  [[ "$IS_GIT" -eq 1 ]] && git -C "$PROJECT_ROOT" ls-files --error-unmatch "$rel" >/dev/null 2>&1
}

# ---------------------------------------------------------------------------
# 1. Multi-Agent Auto-Detection (repo + local environment)
# ---------------------------------------------------------------------------
DETECTED_AGENTS=()
HAS_CLAUDE=0
HAS_GEMINI=0
HAS_CURSOR=0

if command -v claude >/dev/null 2>&1 || [[ -d "${HOME:-}/.claude" ]] || [[ -d "$PROJECT_ROOT/.claude" ]] || [[ -f "$PROJECT_ROOT/CLAUDE.md" ]]; then
  DETECTED_AGENTS+=("claude-code"); HAS_CLAUDE=1
fi
if command -v codex >/dev/null 2>&1 || [[ -d "${HOME:-}/.codex" ]] || [[ -d "$PROJECT_ROOT/.codex" ]]; then
  DETECTED_AGENTS+=("codex-cli")
fi
if command -v gemini >/dev/null 2>&1 || [[ -d "${HOME:-}/.gemini" ]] || [[ -d "$PROJECT_ROOT/.gemini" ]] || [[ -f "$PROJECT_ROOT/GEMINI.md" ]]; then
  DETECTED_AGENTS+=("gemini-cli"); HAS_GEMINI=1
fi
if command -v cursor >/dev/null 2>&1 || [[ -d "$PROJECT_ROOT/.cursor" ]] || [[ -f "$PROJECT_ROOT/.cursorrules" ]]; then
  DETECTED_AGENTS+=("cursor"); HAS_CURSOR=1
fi
if command -v opencode >/dev/null 2>&1 || [[ -d "${HOME:-}/.config/opencode" ]] || [[ -d "$PROJECT_ROOT/.opencode" ]]; then
  DETECTED_AGENTS+=("opencode")
fi
if command -v freebuff >/dev/null 2>&1 || command -v codebuff >/dev/null 2>&1 || [[ -d "$PROJECT_ROOT/.codebuff" ]]; then
  DETECTED_AGENTS+=("freebuff")
fi

LINK_CLAUDE=0
[[ "$CLAUDE_LINK_MODE" == "force" || ( "$CLAUDE_LINK_MODE" == "auto" && "$HAS_CLAUDE" -eq 1 ) ]] && LINK_CLAUDE=1

LINK_GEMINI=0
[[ "$GEMINI_LINK_MODE" == "force" || ( "$GEMINI_LINK_MODE" == "auto" && "$HAS_GEMINI" -eq 1 ) ]] && LINK_GEMINI=1

if [[ "${#DETECTED_AGENTS[@]}" -gt 0 ]]; then
  echo "Agents:   ${DETECTED_AGENTS[*]} (canonical: .agents/skills/, claude-link: $([[ "$LINK_CLAUDE" -eq 1 ]] && echo on || echo off), gemini-link: $([[ "$LINK_GEMINI" -eq 1 ]] && echo on || echo off))"
else
  echo "Agents:   generic/cross-agent (canonical: .agents/skills/)"
fi

# ---------------------------------------------------------------------------
# 2. Safe Migration of Untracked Legacy v2.1/v2.2 Root Files into .agents/
# ---------------------------------------------------------------------------
mkdir -p "$PROJECT_ROOT/.agents/docs" "$PROJECT_ROOT/.agents/roles" "$PROJECT_ROOT/.agents/scripts"

migrate_legacy_file() {
  local rel_src="$1" rel_dst="$2"
  local src="$PROJECT_ROOT/$rel_src" dst="$PROJECT_ROOT/$rel_dst"
  if [[ -f "$src" ]] && ! is_tracked "$rel_src"; then
    if [[ ! -e "$dst" ]]; then
      mkdir -p "$(dirname "$dst")"
      mv "$src" "$dst"
      echo "MIGRATED:  $rel_src -> $rel_dst"
    else
      rm -f "$src"
      echo "CLEANED:   duplicate legacy $rel_src (kept $rel_dst)"
    fi
  fi
}

for f in PROJECT_DISCOVERY.md PROJECT_AUDIT.md PROJECT_BRIEF.md DESIGN.md BACKEND.md GIT.md; do
  migrate_legacy_file "$f" ".agents/docs/$f"
done
migrate_legacy_file "STATE.json" ".agents/STATE.json"
for s in refresh-state.sh update-skills.sh update-skills.ps1; do
  migrate_legacy_file "scripts/$s" ".agents/scripts/$s"
done
rmdir "$PROJECT_ROOT/scripts" 2>/dev/null || true

if [[ -d "$PROJECT_ROOT/agent-roles" ]] && ! is_tracked "agent-roles"; then
  for rf in "$PROJECT_ROOT"/agent-roles/*.md; do
    [[ -f "$rf" ]] || continue
    bn="$(basename "$rf")"
    if [[ ! -e "$PROJECT_ROOT/.agents/roles/$bn" ]]; then
      mv "$rf" "$PROJECT_ROOT/.agents/roles/$bn"
      echo "MIGRATED:  agent-roles/$bn -> .agents/roles/$bn"
    else
      rm -f "$rf"
    fi
  done
  rmdir "$PROJECT_ROOT/agent-roles" 2>/dev/null || true
fi

if [[ -d "$PROJECT_ROOT/.githooks" ]] && ! is_tracked ".githooks"; then
  rm -f "$PROJECT_ROOT/.githooks/pre-commit" "$PROJECT_ROOT/.githooks/post-commit"
  rmdir "$PROJECT_ROOT/.githooks" 2>/dev/null && echo "CLEANED:   legacy .githooks/ (replaced by .agents/githooks/)" || true
fi

# ---------------------------------------------------------------------------
# 3. Strictly-Local Workspace Layout (everything isolated inside .agents/)
# ---------------------------------------------------------------------------
copy_missing() {
  local src="$1" dst="$2"
  if [[ -e "$dst" ]]; then
    echo "PRESERVED: ${dst#$PROJECT_ROOT/}"
  else
    mkdir -p "$(dirname "$dst")"
    cp "$src" "$dst"
    echo "CREATED:   ${dst#$PROJECT_ROOT/}"
  fi
}

for f in PROJECT_DISCOVERY.md PROJECT_AUDIT.md PROJECT_BRIEF.md DESIGN.md BACKEND.md GIT.md CONTEXT_TEMPLATE.md; do
  copy_missing "$PACKAGE_DIR/templates/$f" "$PROJECT_ROOT/.agents/docs/$f"
done
copy_missing "$PACKAGE_DIR/templates/STATE.json" "$PROJECT_ROOT/.agents/STATE.json"

for f in "$PACKAGE_DIR"/agent-roles/*.md; do
  copy_missing "$f" "$PROJECT_ROOT/.agents/roles/$(basename "$f")"
done

for s in refresh-state.sh update-skills.sh update-skills.ps1 uninstall.sh uninstall.ps1; do
  if [[ -f "$PACKAGE_DIR/scripts/$s" ]]; then
    copy_missing "$PACKAGE_DIR/scripts/$s" "$PROJECT_ROOT/.agents/scripts/$s"
    chmod +x "$PROJECT_ROOT/.agents/scripts/$s" 2>/dev/null || true
  fi
done

# Organization-safe AGENTS.md & Cursor alwaysApply pointer
AGENTS_TRACKED=0
is_tracked "AGENTS.md" && AGENTS_TRACKED=1
CREATED_CURSOR_POINTER=0
TARGET_AGENTS_FILE=""

if [[ "$AGENTS_TRACKED" -eq 1 ]]; then
  echo "ORG-SAFE:  Tracked AGENTS.md preserved untouched (zero git diff)."
  TARGET_AGENTS_FILE="$PROJECT_ROOT/.agents/LOCAL_AGENTS.md"
  copy_missing "$PACKAGE_DIR/templates/AGENTS.md" "$TARGET_AGENTS_FILE"
else
  AGENTS_PREEXISTED=0
  [[ -e "$PROJECT_ROOT/AGENTS.md" ]] && AGENTS_PREEXISTED=1
  TARGET_AGENTS_FILE="$PROJECT_ROOT/AGENTS.md"
  copy_missing "$PACKAGE_DIR/templates/AGENTS.md" "$TARGET_AGENTS_FILE"
  if [[ "$AGENTS_PREEXISTED" -eq 0 ]]; then
    touch "$PROJECT_ROOT/.agents/.local-agents-md"
  elif ! grep -q "BEGIN INSTALLED SKILLS" "$TARGET_AGENTS_FILE"; then
    cat >> "$TARGET_AGENTS_FILE" <<'ROUTING_EOF'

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
ROUTING_EOF
    echo "UPDATED:   appended local routing & skill manifest block to untracked AGENTS.md"
  fi
fi

# Always write local-only Cursor alwaysApply pointer when Cursor is detected
if [[ "$HAS_CURSOR" -eq 1 ]]; then
  CURSOR_RULE="$PROJECT_ROOT/.cursor/rules/local-agents.mdc"
  if [[ ! -e "$CURSOR_RULE" ]]; then
    mkdir -p "$(dirname "$CURSOR_RULE")"
    AGENTS_REF="$([[ "$AGENTS_TRACKED" -eq 1 ]] && echo '.agents/LOCAL_AGENTS.md' || echo 'AGENTS.md')"
    cat > "$CURSOR_RULE" <<CURSOR_EOF
---
description: Strictly local personal agent skill auto-loader (excluded from Git)
alwaysApply: true
---
Read \`.agents/RECENT_STATE.md\`, \`.agents/STATE.json\`, and \`$AGENTS_REF\` at session start.
Automatically load every matching \`SKILL.md\` listed in the Installed Skills table of \`$AGENTS_REF\` before writing code and declare \`Active skills: [...]\`.
Follow Full-Scope Mode when asked to "update everything" and \`.agents/docs/GIT.md\` for "commit, push, and bump".
Never stage, commit, or push \`.agents/\`, \`.claude/skills/\`, \`.gemini/skills/\`, or \`.cursor/rules/local-agents.mdc\`.
CURSOR_EOF
    CREATED_CURSOR_POINTER=1
    echo "CREATED:   .cursor/rules/local-agents.mdc (local-only Cursor auto-loader)"
  fi
fi

# ---------------------------------------------------------------------------
# 4. Strictly Local Git Excludes (.git/info/exclude — NEVER touches .gitignore)
# ---------------------------------------------------------------------------
if [[ "$IS_GIT" -eq 1 ]]; then
  EXCLUDE_REL="$(git -C "$PROJECT_ROOT" rev-parse --git-path info/exclude)"
  if [[ "$EXCLUDE_REL" = /* ]]; then EXCLUDE="$EXCLUDE_REL"; else EXCLUDE="$PROJECT_ROOT/$EXCLUDE_REL"; fi
  mkdir -p "$(dirname "$EXCLUDE")"
  touch "$EXCLUDE"

  LOCAL_PATTERNS=("/.agents/" "/agentkit-*.zip" "/context-efficient-agent-project-system-*.zip")
  [[ "$LINK_CLAUDE" -eq 1 ]] && LOCAL_PATTERNS+=("/.claude/skills/")
  [[ "$LINK_GEMINI" -eq 1 ]] && LOCAL_PATTERNS+=("/.gemini/skills/")
  [[ "$AGENTS_TRACKED" -eq 0 ]] && LOCAL_PATTERNS+=("/AGENTS.md")
  [[ "$CREATED_CURSOR_POINTER" -eq 1 || -f "$PROJECT_ROOT/.cursor/rules/local-agents.mdc" ]] && LOCAL_PATTERNS+=("/.cursor/rules/local-agents.mdc")

  for pattern in "${LOCAL_PATTERNS[@]}"; do
    if ! grep -Fxq "$pattern" "$EXCLUDE"; then echo "$pattern" >> "$EXCLUDE"; fi
  done
  echo "LOCAL-ONLY: Updated .git/info/exclude (org .gitignore untouched)."
else
  echo "INFO: No Git repository detected; no Git excludes changed."
fi

# ---------------------------------------------------------------------------
# 5. Organization-Safe Git Hooks (.agents/githooks/ — pre-commit, pre-push, post-commit)
# ---------------------------------------------------------------------------
if [[ "$WITH_GIT_HOOKS" -eq 1 ]]; then
  for hk in post-commit pre-commit pre-push; do
    copy_missing "$PACKAGE_DIR/githooks/$hk" "$PROJECT_ROOT/.agents/githooks/$hk"
    chmod +x "$PROJECT_ROOT/.agents/githooks/$hk" 2>/dev/null || true
  done
  if [[ "$IS_GIT" -eq 1 ]]; then
    CURRENT_HOOKS="$(git -C "$PROJECT_ROOT" config --local --get core.hooksPath 2>/dev/null || true)"
    if [[ -z "$CURRENT_HOOKS" || "$CURRENT_HOOKS" == ".agents/githooks" || "$CURRENT_HOOKS" == ".githooks" ]]; then
      git -C "$PROJECT_ROOT" config --local core.hooksPath .agents/githooks
      echo "GIT HOOKS: Enabled local core.hooksPath = .agents/githooks (pre-commit + pre-push anti-leak active)"
    else
      echo "ORG-SAFE:  Existing team core.hooksPath ($CURRENT_HOOKS) preserved untouched."
    fi
  else
    echo "INFO: No Git repo detected yet; .agents/githooks/ created."
  fi
fi

# ---------------------------------------------------------------------------
# 6. Auto-Seed .agents/STATE.json (HEAD SHA, branch, verify_commands)
# ---------------------------------------------------------------------------
NOW_UTC="$(date -u +"%Y-%m-%dT%H:%M:%SZ" 2>/dev/null || echo "unknown")"
if command -v python3 >/dev/null 2>&1 && [[ -f "$PROJECT_ROOT/.agents/STATE.json" ]]; then
  python3 - "$PROJECT_ROOT" "$NOW_UTC" <<'PYEOF'
import json, subprocess, sys
from pathlib import Path

root = Path(sys.argv[1])
now_utc = sys.argv[2]
state_path = root / ".agents" / "STATE.json"

try:
    state = json.loads(state_path.read_text())
except Exception:
    sys.exit(0)

changed = False
if not state.get("last_verified_commit"):
    sha = subprocess.run(["git", "-C", str(root), "rev-parse", "--short", "HEAD"], capture_output=True, text=True).stdout.strip()
    branch = subprocess.run(["git", "-C", str(root), "rev-parse", "--abbrev-ref", "HEAD"], capture_output=True, text=True).stdout.strip()
    if sha:
        state["last_verified_commit"] = sha
        state["last_verified_at"] = now_utc
        changed = True
    if branch and not state.get("branch"):
        state["branch"] = branch
        changed = True

if not state.get("verify_commands"):
    cmds = []
    pkg_json = root / "package.json"
    if pkg_json.is_file():
        try:
            scripts = json.loads(pkg_json.read_text()).get("scripts", {})
            pm = "pnpm" if (root / "pnpm-lock.yaml").exists() else ("yarn" if (root / "yarn.lock").exists() else ("bun" if (root / "bun.lockb").exists() or (root / "bun.lock").exists() else "npm"))
            run = f"{pm} run" if pm == "npm" else pm
            for key in ("typecheck", "lint", "test", "build"):
                if key in scripts:
                    cmds.append(f"{run} {key}")
        except Exception:
            pass
    if (root / "pubspec.yaml").is_file():
        cmds.extend(["flutter analyze", "flutter test"])
    if (root / "build.gradle").is_file() or (root / "build.gradle.kts").is_file():
        cmds.append("./gradlew test")
    if (root / "pyproject.toml").is_file() or (root / "requirements.txt").is_file():
        cmds.append("pytest")
    if (root / "go.mod").is_file():
        cmds.append("go test ./...")
    if (root / "Cargo.toml").is_file():
        cmds.append("cargo test")
    if cmds:
        state["verify_commands"] = cmds
        changed = True

if changed:
    state_path.write_text(json.dumps(state, indent=2) + "\n")
    print(f"SEEDED:    .agents/STATE.json (commit={state.get('last_verified_commit') or 'none'}, verify_commands={len(state.get('verify_commands', []))})")
PYEOF
fi

bash "$PROJECT_ROOT/.agents/scripts/refresh-state.sh" "$PROJECT_ROOT" || true

# ---------------------------------------------------------------------------
# 7. Framework-Aware Skill Cherry-Picking (Lean 2026 Stack)
# ---------------------------------------------------------------------------
SELECTED_SKILLS=()
add_skill() {
  local s="$1"
  local existing
  for existing in "${SELECTED_SKILLS[@]:-}"; do
    [[ "$existing" == "$s" ]] && return 0
  done
  SELECTED_SKILLS+=("$s")
}

find_manifests() {
  find "$PROJECT_ROOT" -maxdepth 4 \
    \( -name node_modules -o -name .git -o -name dist -o -name build -o -name .next -o -name .nuxt -o -name out -o -name target -o -name .venv -o -name venv -o -name vendor -o -name .agents -o -name .claude -o -name .gemini -o -name .githooks -o -name Pods -o -name DerivedData -o -name .dart_tool \) -prune \
    -o "$@" -print 2>/dev/null || true
}

IS_FLUTTER=0
IS_EXPO_RN=0
IS_CAPACITOR_TAURI=0
HAS_WEB_REACT=0
HAS_VUE=0
HAS_WEB_UI=0
HAS_SUPABASE=0
HAS_BACKEND=0
HAS_NATIVE_ANDROID=0
HAS_NATIVE_IOS=0
DETECTED_STACKS=()

if [[ "$AUTO_DETECT" -eq 1 && "$PROFILES" != "none" ]]; then
  if [[ -n "$(find_manifests -maxdepth 3 -type f -name 'pubspec.yaml' | head -n 1)" ]]; then
    IS_FLUTTER=1
    DETECTED_STACKS+=("flutter")
  fi

  while IFS= read -r pkg_file; do
    [[ -f "$pkg_file" ]] || continue
    pkg_lc="$(tr '[:upper:]' '[:lower:]' < "$pkg_file")"
    if [[ "$pkg_lc" == *'"expo"'* || "$pkg_lc" == *'"react-native"'* ]]; then
      IS_EXPO_RN=1
    fi
    if [[ "$pkg_lc" == *'"@capacitor/'* || "$pkg_lc" == *'"@tauri-apps/'* ]]; then
      IS_CAPACITOR_TAURI=1
    fi
    if [[ "$pkg_lc" == *'"react-dom"'* || "$pkg_lc" == *'"next"'* ]]; then
      HAS_WEB_REACT=1
      HAS_WEB_UI=1
    fi
    if [[ "$pkg_lc" == *'"vue"'* || "$pkg_lc" == *'"nuxt"'* ]]; then
      HAS_VUE=1
      HAS_WEB_UI=1
    fi
    if [[ "$pkg_lc" == *'"vite"'* || "$pkg_lc" == *'"svelte"'* || "$pkg_lc" == *'"astro"'* || "$pkg_lc" == *'"@angular/core"'* ]]; then
      HAS_WEB_UI=1
    fi
    if [[ "$pkg_lc" == *'"tailwindcss"'* && "$IS_EXPO_RN" -eq 0 ]]; then
      HAS_WEB_UI=1
    fi
    if [[ "$pkg_lc" == *'@supabase/'* ]]; then
      HAS_SUPABASE=1
      HAS_BACKEND=1
    fi
    if [[ "$pkg_lc" == *'"express"'* || "$pkg_lc" == *'"fastify"'* || "$pkg_lc" == *'"@nestjs/'* || "$pkg_lc" == *'"prisma"'* || "$pkg_lc" == *'"drizzle-orm"'* || "$pkg_lc" == *'"next-auth"'* || "$pkg_lc" == *'"@auth/'* || "$pkg_lc" == *'"@clerk/'* || "$pkg_lc" == *'"firebase"'* || "$pkg_lc" == *'"mongoose"'* || "$pkg_lc" == *'"pg"'* || "$pkg_lc" == *'"jsonwebtoken"'* ]]; then
      HAS_BACKEND=1
    fi
  done < <(find_manifests -maxdepth 3 -type f -name "package.json")

  if [[ "$IS_FLUTTER" -eq 0 && "$IS_EXPO_RN" -eq 0 ]]; then
    if [[ -n "$(find_manifests -maxdepth 2 -type f -name 'index.html' | head -n 1)" ]]; then
      HAS_WEB_UI=1
    fi
  fi

  if [[ -n "$(find_manifests -maxdepth 3 -type d -name 'supabase' | head -n 1)" ]]; then
    HAS_SUPABASE=1
    HAS_BACKEND=1
  fi

  if [[ "$IS_FLUTTER" -eq 0 && "$IS_EXPO_RN" -eq 0 && "$IS_CAPACITOR_TAURI" -eq 0 ]]; then
    if [[ -n "$(find_manifests -maxdepth 3 -type f \( -name 'build.gradle' -o -name 'build.gradle.kts' -o -name 'settings.gradle.kts' \) | head -n 1)" ]]; then
      HAS_NATIVE_ANDROID=1
      DETECTED_STACKS+=("android")
    fi
    if [[ -n "$(find_manifests -maxdepth 3 \( -name 'Package.swift' -o -name '*.xcodeproj' -o -name '*.xcworkspace' \) | head -n 1)" ]]; then
      HAS_NATIVE_IOS=1
      DETECTED_STACKS+=("ios")
    fi
  fi

  if [[ -n "$(find_manifests -maxdepth 2 -type f \( -name 'requirements.txt' -o -name 'pyproject.toml' -o -name 'go.mod' -o -name 'Cargo.toml' -o -name 'Gemfile' -o -name 'composer.json' -o -name 'pom.xml' \) | head -n 1)" ]]; then
    HAS_BACKEND=1
  fi

  [[ "$IS_EXPO_RN" -eq 1 ]] && DETECTED_STACKS+=("expo/react-native")
  [[ "$HAS_WEB_REACT" -eq 1 ]] && DETECTED_STACKS+=("react/next")
  [[ "$HAS_VUE" -eq 1 ]] && DETECTED_STACKS+=("vue")
  [[ "$HAS_WEB_UI" -eq 1 && "$HAS_WEB_REACT" -eq 0 && "$HAS_VUE" -eq 0 ]] && DETECTED_STACKS+=("web")
  [[ "$HAS_SUPABASE" -eq 1 ]] && DETECTED_STACKS+=("supabase")
  [[ "$HAS_BACKEND" -eq 1 && "$HAS_SUPABASE" -eq 0 ]] && DETECTED_STACKS+=("backend")

  if [[ "$HAS_WEB_REACT" -eq 1 ]]; then
    add_skill "react-best-practices"
  fi
  if [[ "$HAS_WEB_UI" -eq 1 ]]; then
    add_skill "frontend-design"
    add_skill "web-design-guidelines"
    add_skill "agent-browser"
  fi
  if [[ "$HAS_VUE" -eq 1 ]]; then
    add_skill "antfu-skills"
  fi
  if [[ "$IS_EXPO_RN" -eq 1 ]]; then
    add_skill "expo-skills"
    add_skill "react-native-skills"
    add_skill "frontend-design"
  fi
  if [[ "$IS_FLUTTER" -eq 1 ]]; then
    add_skill "frontend-design"
  fi
  if [[ "$HAS_NATIVE_ANDROID" -eq 1 ]]; then
    add_skill "android-skills"
  fi
  if [[ "$HAS_NATIVE_IOS" -eq 1 ]]; then
    add_skill "swiftui-agent-skill"
  fi
  if [[ "$HAS_SUPABASE" -eq 1 ]]; then
    add_skill "supabase"
    add_skill "supabase-postgres-best-practices"
  fi
  if [[ "$HAS_BACKEND" -eq 1 ]]; then
    add_skill "differential-review"
  fi
fi

# Honor explicitly requested --profiles
IFS=',' read -r -a PROFILE_ARR <<< "$PROFILES"
for raw_p in "${PROFILE_ARR[@]}"; do
  p="$(printf '%s' "$raw_p" | tr '[:upper:]' '[:lower:]' | tr -d ' ')"
  case "$p" in
    ""|"none") ;;
    "core")
      add_skill "verification-before-completion"
      add_skill "planning-with-files"
      add_skill "tdd"
      add_skill "grill-me"
      add_skill "find-skills"
      ;;
    "web")
      add_skill "frontend-design"
      add_skill "web-design-guidelines"
      add_skill "agent-browser"
      [[ "$AUTO_DETECT" -eq 0 || "$HAS_WEB_REACT" -eq 1 ]] && add_skill "react-best-practices"
      ;;
    "react") add_skill "react-best-practices" ;;
    "vue") add_skill "antfu-skills" ;;
    "android") add_skill "android-skills" ;;
    "ios") add_skill "swiftui-agent-skill" ;;
    "expo")
      add_skill "expo-skills"
      add_skill "react-native-skills"
      ;;
    "supabase")
      add_skill "supabase"
      add_skill "supabase-postgres-best-practices"
      ;;
    "security") add_skill "differential-review" ;;
    *) echo "WARNING: Unknown profile '$p' ignored." ;;
  esac
done

echo "Stacks:   ${DETECTED_STACKS[*]:-core-only}"
echo "Skills:   ${SELECTED_SKILLS[*]:-none}"

# ---------------------------------------------------------------------------
# 8. Fresh-First, Bundled-Fallback Skill Installer (ONLY cherry-picked skills)
# ---------------------------------------------------------------------------
TMP="$(mktemp -d)"
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT

MANIFEST="$PROJECT_ROOT/.agents/skills/.installed-manifest.json"
BUNDLE_MANIFEST="$PACKAGE_DIR/bundled-skills/.bundle-manifest.json"
MANIFEST_ENTRIES=()

link_for_harness() {
  local skill_name="$1" harness_dir="$2"
  local target="$PROJECT_ROOT/.agents/skills/$skill_name"
  local link_path="$PROJECT_ROOT/$harness_dir/$skill_name"
  [[ -e "$target/SKILL.md" ]] || return 0
  mkdir -p "$PROJECT_ROOT/$harness_dir"
  if [[ -e "$link_path" || -L "$link_path" ]]; then
    return 0
  fi
  ln -s "../../.agents/skills/$skill_name" "$link_path" 2>/dev/null || cp -R "$target" "$link_path"
  echo "LINKED:    $harness_dir/$skill_name -> ../../.agents/skills/$skill_name"
}

link_for_all_harnesses() {
  local skill_name="$1"
  if [[ "$LINK_CLAUDE" -eq 1 ]]; then link_for_harness "$skill_name" ".claude/skills"; fi
  if [[ "$LINK_GEMINI" -eq 1 ]]; then link_for_harness "$skill_name" ".gemini/skills"; fi
  return 0
}

audit_skill_scripts() {
  local dest="$1" skill_name="$2"
  local found
  found="$(find "$dest" -type f \( -name '*.sh' -o -name '*.ps1' -o -name '*.py' -o -name '*.js' -o -name '*.ts' -o -name '*.exe' -o -name '*.dll' \) 2>/dev/null | head -n 5 || true)"
  if [[ -n "$found" ]]; then
    echo "AUDIT WARN: $skill_name contains scripts/binaries — inspect before trusting:"
    echo "$found" | sed 's/^/            /'
  fi
}

get_bundled_sha() {
  local skill_name="$1"
  if [[ -f "$BUNDLE_MANIFEST" ]]; then
    awk -v s="\"$skill_name\"" '
      $0 ~ s { found=1 }
      found && /"commit"/ {
        gsub(/.*"commit"[[:space:]]*:[[:space:]]*"/, "")
        gsub(/".*/, "")
        print; exit
      }
    ' "$BUNDLE_MANIFEST" 2>/dev/null || echo "bundled"
  else
    echo "bundled"
  fi
}

run_git_clone() {
  local repo="$1" clone_dir="$2"
  if command -v timeout >/dev/null 2>&1; then
    GIT_TERMINAL_PROMPT=0 timeout "$CLONE_TIMEOUT" git clone --depth 1 "$repo" "$clone_dir" >/dev/null 2>&1
  else
    GIT_TERMINAL_PROMPT=0 git clone --depth 1 "$repo" "$clone_dir" >/dev/null 2>&1
  fi
}

install_skill() {
  local repo="$1" preferred_subpath="$2" fallback_hint="$3" skill_name="$4"
  local dest="$PROJECT_ROOT/.agents/skills/$skill_name"
  local bundled_src="$PACKAGE_DIR/bundled-skills/$skill_name"

  if [[ -e "$dest/SKILL.md" && "$UPDATE_EXISTING" -eq 0 ]]; then
    echo "SKILL PRESERVED: .agents/skills/$skill_name"
    link_for_all_harnesses "$skill_name"
    MANIFEST_ENTRIES+=("{\"name\":\"$skill_name\",\"repo\":\"$repo\",\"subpath\":\"$preferred_subpath\",\"source\":\"preserved\",\"commit\":\"existing\",\"installed_at\":\"$NOW_UTC\"}")
    return 0
  fi

  local installed_from=""
  local sha="unknown"
  local match=""

  if [[ "$OFFLINE" -eq 0 ]] && command -v git >/dev/null 2>&1; then
    local repo_key
    repo_key="$(printf '%s' "$repo" | tr '/:.' '_')"
    local clone_dir="$TMP/$repo_key"
    local clone_ok=1
    if [[ ! -d "$clone_dir/.git" ]]; then
      if [[ -f "$TMP/$repo_key.failed" ]] || ! run_git_clone "$repo" "$clone_dir"; then
        touch "$TMP/$repo_key.failed"
        clone_ok=0
      fi
    fi

    if [[ "$clone_ok" -eq 1 && -d "$clone_dir/.git" ]]; then
      sha="$(git -C "$clone_dir" rev-parse --short HEAD 2>/dev/null || echo 'unknown')"
      if [[ -n "$preferred_subpath" && "$preferred_subpath" != "." && -f "$clone_dir/$preferred_subpath/SKILL.md" ]]; then
        match="$clone_dir/$preferred_subpath"
      elif [[ "$preferred_subpath" == "." && -f "$clone_dir/SKILL.md" ]]; then
        match="$clone_dir"
      else
        while IFS= read -r candidate; do
          local hay
          hay="$(tr '[:upper:]' '[:lower:]' < "$candidate")"
          if [[ "$hay" == *"$fallback_hint"* ]]; then
            match="$(dirname "$candidate")"
            break
          fi
        done < <(find "$clone_dir" -maxdepth 5 -name SKILL.md -type f | sort)
        if [[ -z "$match" && -f "$clone_dir/SKILL.md" ]]; then
          match="$clone_dir"
        fi
      fi
      [[ -n "$match" ]] && installed_from="upstream"
    fi
  fi

  if [[ -z "$match" && -f "$bundled_src/SKILL.md" ]]; then
    match="$bundled_src"
    sha="$(get_bundled_sha "$skill_name")"
    installed_from="bundled"
  fi

  if [[ -z "$match" ]]; then
    echo "WARNING: Could not install $skill_name (upstream unavailable and no bundled copy found)."
    return 0
  fi

  rm -rf "$dest"
  mkdir -p "$dest"
  (cd "$match" && tar --exclude='.git' -cf - .) | (cd "$dest" && tar -xf -)

  if [[ -f "$dest/SKILL.md" ]]; then
    echo "SKILL INSTALLED: .agents/skills/$skill_name ($installed_from @ $sha)"
    audit_skill_scripts "$dest" "$skill_name"
    link_for_all_harnesses "$skill_name"
    MANIFEST_ENTRIES+=("{\"name\":\"$skill_name\",\"repo\":\"$repo\",\"subpath\":\"$preferred_subpath\",\"source\":\"$installed_from\",\"commit\":\"$sha\",\"installed_at\":\"$NOW_UTC\"}")
  else
    echo "WARNING: Skill verification failed for $skill_name."
  fi
}

install_skill_by_name() {
  case "$1" in
    verification-before-completion) install_skill "https://github.com/obra/superpowers.git" "skills/verification-before-completion" "verification-before-completion" "verification-before-completion" ;;
    planning-with-files) install_skill "https://github.com/OthmanAdi/planning-with-files.git" ".agents/skills/planning-with-files" "planning-with-files" "planning-with-files" ;;
    tdd) install_skill "https://github.com/mattpocock/skills.git" "skills/engineering/tdd" "red-green" "tdd" ;;
    grill-me) install_skill "https://github.com/mattpocock/skills.git" "skills/productivity/grill-me" "grill-me" "grill-me" ;;
    find-skills) install_skill "https://github.com/vercel-labs/skills.git" "skills/find-skills" "find-skills" "find-skills" ;;
    frontend-design) install_skill "https://github.com/anthropics/skills.git" "skills/frontend-design" "frontend-design" "frontend-design" ;;
    web-design-guidelines) install_skill "https://github.com/vercel-labs/agent-skills.git" "skills/web-design-guidelines" "web-design-guidelines" "web-design-guidelines" ;;
    agent-browser) install_skill "https://github.com/vercel-labs/agent-browser.git" "skills/agent-browser" "agent-browser" "agent-browser" ;;
    react-best-practices) install_skill "https://github.com/vercel-labs/agent-skills.git" "skills/react-best-practices" "react-best-practices" "react-best-practices" ;;
    antfu-skills) install_skill "https://github.com/antfu/skills.git" "skills/vue" "vue" "antfu-skills" ;;
    android-skills) install_skill "https://github.com/android/skills.git" "jetpack-compose/jetpack-compose-performance" "compose" "android-skills" ;;
    swiftui-agent-skill) install_skill "https://github.com/twostraws/swiftui-agent-skill.git" "swiftui-pro" "swiftui" "swiftui-agent-skill" ;;
    expo-skills) install_skill "https://github.com/expo/skills.git" "plugins/expo/skills/expo-overview" "expo" "expo-skills" ;;
    react-native-skills) install_skill "https://github.com/vercel-labs/agent-skills.git" "skills/react-native-skills" "react-native" "react-native-skills" ;;
    supabase) install_skill "https://github.com/supabase/agent-skills.git" "skills/supabase" "supabase" "supabase" ;;
    supabase-postgres-best-practices) install_skill "https://github.com/supabase/agent-skills.git" "skills/supabase-postgres-best-practices" "postgres" "supabase-postgres-best-practices" ;;
    differential-review) install_skill "https://github.com/trailofbits/skills.git" "plugins/differential-review/skills/differential-review" "differential-review" "differential-review" ;;
  esac
}

for skill in "${SELECTED_SKILLS[@]:-}"; do
  [[ -n "$skill" ]] && install_skill_by_name "$skill"
done

# Optional prune of unselected skills
UNSELECTED_EXTRAS=()
if [[ -d "$PROJECT_ROOT/.agents/skills" ]]; then
  for d in "$PROJECT_ROOT/.agents/skills"/*; do
    [[ -d "$d" ]] || continue
    bn="$(basename "$d")"
    keep=0
    for s in "${SELECTED_SKILLS[@]:-}"; do
      [[ "$s" == "$bn" ]] && keep=1 && break
    done
    if [[ "$keep" -eq 0 ]]; then
      if [[ "$PRUNE_UNSELECTED" -eq 1 ]]; then
        rm -rf "$d"
        rm -rf "$PROJECT_ROOT/.claude/skills/$bn" "$PROJECT_ROOT/.gemini/skills/$bn" 2>/dev/null || true
        echo "PRUNED:    .agents/skills/$bn (not needed for this stack)"
      else
        UNSELECTED_EXTRAS+=("$bn")
      fi
    fi
  done
fi

if [[ "${#UNSELECTED_EXTRAS[@]}" -gt 0 ]]; then
  echo "INFO:      Extra unselected skills still in .agents/skills/: ${UNSELECTED_EXTRAS[*]}"
  echo "           Re-run with --prune to remove them."
fi

if [[ "${#MANIFEST_ENTRIES[@]}" -gt 0 ]]; then
  mkdir -p "$(dirname "$MANIFEST")"
  {
    echo '{"installed_skills":['
    local_i=0
    for entry in "${MANIFEST_ENTRIES[@]}"; do
      local_i=$((local_i + 1))
      if [[ "$local_i" -lt "${#MANIFEST_ENTRIES[@]}" ]]; then
        echo "  $entry,"
      else
        echo "  $entry"
      fi
    done
    echo ']}'
  } > "$MANIFEST"
  echo "MANIFEST:  .agents/skills/.installed-manifest.json"
fi

# ---------------------------------------------------------------------------
# 9. Auto-Inject Installed Skills Manifest into AGENTS.md / LOCAL_AGENTS.md
# ---------------------------------------------------------------------------
skill_trigger_desc() {
  case "$1" in
    verification-before-completion) echo "ALWAYS before claiming any task, build, lint, or test passes" ;;
    planning-with-files) echo "Multi-file features, refactors, or 'update everything' sweeps (tracks checklist in files)" ;;
    tdd) echo "Implementing new behavior, bug fixes, or refactors with red-green-refactor tests" ;;
    grill-me) echo "Unclear requirements, architecture decisions, or pre-build discovery interviews" ;;
    find-skills) echo "When a niche framework/tool needs an on-demand skill not yet installed" ;;
    frontend-design) echo "Creating or redesigning UI pages, components, typography, and visual direction" ;;
    web-design-guidelines) echo "Reviewing UI code for UX, accessibility, and Web Interface Guidelines compliance" ;;
    agent-browser) echo "Opening the running web app in a browser to verify flows, DOM, console logs, and UI" ;;
    react-best-practices) echo "React / Next.js components, RSC boundaries, hooks, rendering, and bundle performance" ;;
    antfu-skills) echo "Vue / Nuxt components, composables, and script-setup patterns" ;;
    android-skills) echo "Android Jetpack Compose UI, state stability, and performance" ;;
    swiftui-agent-skill) echo "iOS / macOS SwiftUI views, navigation, and performance" ;;
    expo-skills) echo "Expo routing, EAS builds, native config, and project workflows" ;;
    react-native-skills) echo "React Native lists, navigation, animations, and native UI" ;;
    supabase) echo "Supabase auth, RLS, edge functions, storage, and client queries" ;;
    supabase-postgres-best-practices) echo "PostgreSQL schema design, indexes, queries, and RLS performance" ;;
    differential-review) echo "Security-sensitive diffs, auth, API routes, and pre-merge reviews" ;;
    *) echo "Auto-load whenever the task matches this skill's domain" ;;
  esac
}

if [[ -n "$TARGET_AGENTS_FILE" && -f "$TARGET_AGENTS_FILE" ]] && grep -q "BEGIN INSTALLED SKILLS" "$TARGET_AGENTS_FILE"; then
  SKILL_TABLE_FILE="$TMP/installed_skills_block.md"
  {
    echo "<!-- BEGIN INSTALLED SKILLS -->"
    echo "> **AUTO-LOAD RULE**: Before editing code, load EVERY matching \`SKILL.md\` below and state \`Active skills: [...]\` in your response."
    echo ""
    echo "| Skill | Load Path | Mandatory Auto-Trigger |"
    echo "|---|---|---|"
    if [[ -d "$PROJECT_ROOT/.agents/skills" ]]; then
      while IFS= read -r sfile; do
        sname="$(basename "$(dirname "$sfile")")"
        strig="$(skill_trigger_desc "$sname")"
        echo "| \`$sname\` | \`.agents/skills/$sname/SKILL.md\` | $strig |"
      done < <(find "$PROJECT_ROOT/.agents/skills" -maxdepth 2 -name SKILL.md -type f | sort)
    fi
    echo "<!-- END INSTALLED SKILLS -->"
  } > "$SKILL_TABLE_FILE"

  awk -v block_file="$SKILL_TABLE_FILE" '
    /<!-- BEGIN INSTALLED SKILLS -->/ {
      while ((getline line < block_file) > 0) print line
      close(block_file)
      in_block = 1
      next
    }
    /<!-- END INSTALLED SKILLS -->/ {
      in_block = 0
      next
    }
    !in_block { print }
  ' "$TARGET_AGENTS_FILE" > "$TMP/agents_updated.md" && mv "$TMP/agents_updated.md" "$TARGET_AGENTS_FILE"
  echo "INJECTED:  Auto-generated Installed Skills table into ${TARGET_AGENTS_FILE#$PROJECT_ROOT/}"
fi

# ---------------------------------------------------------------------------
# 10. Hard Verification Gate + Org-Repo Git Cleanliness Check
# ---------------------------------------------------------------------------
echo
echo "Verification:"
for f in .agents/STATE.json .agents/RECENT_STATE.md .agents/scripts/refresh-state.sh .agents/scripts/update-skills.sh .agents/scripts/uninstall.sh; do
  [[ -s "$PROJECT_ROOT/$f" ]] && echo "OK $f" || echo "MISSING $f"
done

SKILL_COUNT=0
if [[ -d "$PROJECT_ROOT/.agents/skills" ]]; then
  while IFS= read -r s; do
    echo "OK ${s#$PROJECT_ROOT/}"
    SKILL_COUNT=$((SKILL_COUNT + 1))
  done < <(find "$PROJECT_ROOT/.agents/skills" -maxdepth 2 -name SKILL.md -type f | sort)
fi

if [[ "$PROFILES" != "none" && "$SKILL_COUNT" -eq 0 ]]; then
  echo "ERROR: Verification failed — zero skills were installed under .agents/skills/." >&2
  exit 1
fi

if [[ "$IS_GIT" -eq 1 ]]; then
  LEAK_STATUS="$(git -C "$PROJECT_ROOT" status --porcelain -- .agents .claude/skills .gemini/skills .cursor/rules/local-agents.mdc AGENTS.md 2>/dev/null || true)"
  if [[ -n "$LEAK_STATUS" ]]; then
    echo "WARNING: Git sees local agent files in status:" >&2
    echo "$LEAK_STATUS" >&2
  else
    echo "ORG-SAFE CHECK: PASS (0 local agent files visible to Git)"
  fi
fi

echo "Done ($SKILL_COUNT skills verified). All files isolated strictly locally."
