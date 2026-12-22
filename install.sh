#!/usr/bin/env bash
# AgentKit v2.5.0 — One-Line Remote Installer (macOS / Linux / Git Bash)
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/carlotata/agentkit/main/install.sh | bash
#   curl -fsSL https://raw.githubusercontent.com/carlotata/agentkit/main/install.sh | bash -s -- --offline
set -euo pipefail

AGENTKIT_REPO="${AGENTKIT_REPO:-https://github.com/carlotata/agentkit.git}"
AGENTKIT_BRANCH="${AGENTKIT_BRANCH:-main}"
TARGET_PROJECT="$(pwd)"

TMP_DIR="$(mktemp -d)"
cleanup() { rm -rf "$TMP_DIR"; }
trap cleanup EXIT

echo "Fetching AgentKit ($AGENTKIT_BRANCH) into temporary directory..."

if command -v git >/dev/null 2>&1; then
  GIT_TERMINAL_PROMPT=0 git clone --depth 1 --branch "$AGENTKIT_BRANCH" "$AGENTKIT_REPO" "$TMP_DIR/agentkit" >/dev/null 2>&1
  PKG_DIR="$TMP_DIR/agentkit"
else
  # Tarball fallback when git is unavailable
  ARCHIVE_URL="${AGENTKIT_REPO%.git}/archive/refs/heads/${AGENTKIT_BRANCH}.tar.gz"
  curl -fsSL "$ARCHIVE_URL" | tar -xz -C "$TMP_DIR"
  PKG_DIR="$(find "$TMP_DIR" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
fi

if [[ -z "${PKG_DIR:-}" || ! -f "$PKG_DIR/scripts/setup.sh" ]]; then
  echo "ERROR: Could not locate scripts/setup.sh in downloaded AgentKit package." >&2
  exit 1
fi

bash "$PKG_DIR/scripts/setup.sh" --project "$TARGET_PROJECT" --prune "$@"
