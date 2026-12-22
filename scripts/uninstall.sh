#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="${1:-$PWD}"
PROJECT_ROOT="$(cd "$PROJECT_ROOT" && pwd)"

if git -C "$PROJECT_ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  CURR_HOOKS="$(git -C "$PROJECT_ROOT" config --local --get core.hooksPath 2>/dev/null || true)"
  if [[ "$CURR_HOOKS" == ".agents/githooks" ]]; then
    git -C "$PROJECT_ROOT" config --local --unset core.hooksPath || true
    echo "UNSET:   git core.hooksPath (.agents/githooks)"
  fi
fi

if [[ -f "$PROJECT_ROOT/.agents/.local-agents-md" && -f "$PROJECT_ROOT/AGENTS.md" ]]; then
  rm -f "$PROJECT_ROOT/AGENTS.md"
  echo "REMOVED: local-only AGENTS.md"
fi

if [[ -f "$PROJECT_ROOT/.cursor/rules/local-agents.mdc" ]]; then
  rm -f "$PROJECT_ROOT/.cursor/rules/local-agents.mdc"
  rmdir "$PROJECT_ROOT/.cursor/rules" 2>/dev/null || true
  echo "REMOVED: .cursor/rules/local-agents.mdc"
fi

if [[ -d "$PROJECT_ROOT/.claude/skills" ]]; then
  rm -rf "$PROJECT_ROOT/.claude/skills"
  rmdir "$PROJECT_ROOT/.claude" 2>/dev/null || true
  echo "REMOVED: .claude/skills/"
fi

if [[ -d "$PROJECT_ROOT/.agents" ]]; then
  rm -rf "$PROJECT_ROOT/.agents"
  echo "REMOVED: .agents/"
fi

echo "Clean uninstall complete. Organization repo files untouched."
