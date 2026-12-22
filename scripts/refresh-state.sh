#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="${1:-$PWD}"
if [[ ! -d "$PROJECT_ROOT" ]]; then
  echo "ERROR: directory not found: $PROJECT_ROOT" >&2
  exit 1
fi
PROJECT_ROOT="$(cd "$PROJECT_ROOT" && pwd)"

OUT_FILE="$PROJECT_ROOT/.agents/RECENT_STATE.md"
STATE_FILE="$PROJECT_ROOT/.agents/STATE.json"
mkdir -p "$(dirname "$OUT_FILE")"

NOW_UTC="$(date -u +"%Y-%m-%dT%H:%M:%SZ" 2>/dev/null || echo "unknown")"

if git -C "$PROJECT_ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  BRANCH="$(git -C "$PROJECT_ROOT" rev-parse --abbrev-ref HEAD 2>/dev/null || echo "detached")"
  HEAD_SHA="$(git -C "$PROJECT_ROOT" rev-parse --short HEAD 2>/dev/null || echo "no-commits")"
  STATUS_OUT="$(git -C "$PROJECT_ROOT" status --short 2>/dev/null || true)"
  LOG_OUT="$(git -C "$PROJECT_ROOT" log --oneline -10 2>/dev/null || echo "(no commits yet)")"
  STAT_OUT="$(git -C "$PROJECT_ROOT" log -n 3 --stat --oneline 2>/dev/null || echo "(no commits yet)")"
else
  BRANCH="no-git"
  HEAD_SHA="no-git"
  STATUS_OUT="(not a git repository)"
  LOG_OUT="(not a git repository)"
  STAT_OUT="(not a git repository)"
fi

STATE_SHA=""
if [[ -f "$STATE_FILE" ]]; then
  STATE_SHA="$(grep -E '"last_verified_commit"' "$STATE_FILE" | head -n 1 | sed -E 's/.*"last_verified_commit"[[:space:]]*:[[:space:]]*"([^"]*)".*/\1/' || true)"
fi

DRIFT_STATUS="OK (.agents/STATE.json matches HEAD)"
if [[ "$HEAD_SHA" == "no-commits" || "$HEAD_SHA" == "no-git" ]]; then
  DRIFT_STATUS="INITIAL (no verified commit recorded yet)"
elif [[ -z "$STATE_SHA" ]]; then
  DRIFT_STATUS="DRIFT DETECTED: .agents/STATE.json last_verified_commit is empty while HEAD is $HEAD_SHA. Trust Git/code over docs and refresh .agents/STATE.json."
elif [[ "$STATE_SHA" != "$HEAD_SHA" ]]; then
  DRIFT_STATUS="DRIFT DETECTED: .agents/STATE.json is at $STATE_SHA but HEAD is $HEAD_SHA. Inspect git log/diff and reconcile docs + .agents/STATE.json before editing."
fi

cat > "$OUT_FILE" <<STATE_EOF
# Auto-Generated Repo State (Do Not Hand-Edit — Strictly Local)

- **Generated (UTC)**: $NOW_UTC
- **Branch**: \`$BRANCH\`
- **HEAD**: \`$HEAD_SHA\`
- **STATE.json last_verified_commit**: \`${STATE_SHA:-<empty>}\`
- **Drift Check**: **$DRIFT_STATUS**

## Working tree (\`git status --short\`)
\`\`\`text
${STATUS_OUT:-<clean>}
\`\`\`

## Recent commits (\`git log --oneline -10\`)
\`\`\`text
$LOG_OUT
\`\`\`

## Recently changed files (last 3 commits)
\`\`\`text
$STAT_OUT
\`\`\`
STATE_EOF

echo "STATE REFRESHED: ${OUT_FILE#$PROJECT_ROOT/} ($DRIFT_STATUS)"
