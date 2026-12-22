#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="${1:-$PWD}"
PROJECT_ROOT="$(cd "$PROJECT_ROOT" && pwd)"
MANIFEST="$PROJECT_ROOT/.agents/skills/.installed-manifest.json"
CLONE_TIMEOUT=15

if [[ ! -f "$MANIFEST" ]]; then
  echo "ERROR: $MANIFEST not found. Run setup.sh first." >&2
  exit 1
fi
if ! command -v git >/dev/null 2>&1; then
  echo "ERROR: git is required to update skills from upstream." >&2
  exit 1
fi

TMP="$(mktemp -d)"
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT

python3 - "$PROJECT_ROOT" "$MANIFEST" "$TMP" "$CLONE_TIMEOUT" <<'PYEOF'
import json, os, shutil, subprocess, sys
from datetime import datetime, timezone
from pathlib import Path

root = Path(sys.argv[1])
manifest_path = Path(sys.argv[2])
tmp = Path(sys.argv[3])
timeout = int(sys.argv[4])

data = json.loads(manifest_path.read_text())
entries = data.get("installed_skills", [])
clones = {}
updated = 0
now_utc = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

for entry in entries:
    name = entry["name"]
    repo = entry.get("repo", "")
    subpath = entry.get("subpath", "")
    old_sha = entry.get("commit", "")
    if not repo:
        continue
    if repo not in clones:
        cdir = tmp / repo.replace("https://github.com/", "").replace("/", "_").replace(".git", "")
        env = os.environ.copy()
        env["GIT_TERMINAL_PROMPT"] = "0"
        try:
            r = subprocess.run(["git", "clone", "--depth", "1", repo, str(cdir)], capture_output=True, text=True, timeout=timeout, env=env)
            clones[repo] = cdir if r.returncode == 0 else None
        except Exception:
            clones[repo] = None
    cdir = clones[repo]
    if not cdir:
        print(f"SKIP (offline/unreachable): {name}")
        continue
    sha = subprocess.run(["git", "-C", str(cdir), "rev-parse", "--short", "HEAD"], capture_output=True, text=True).stdout.strip() or "unknown"
    src = cdir if subpath == "." else (cdir / subpath if subpath else None)
    if not src or not (src / "SKILL.md").is_file():
        print(f"SKIP (subpath changed): {name} ({subpath})")
        continue
    if sha == old_sha and entry.get("source") == "upstream":
        print(f"UP-TO-DATE: {name} ({sha})")
        continue
    dest = root / ".agents" / "skills" / name
    if dest.exists():
        shutil.rmtree(dest)
    shutil.copytree(src, dest, ignore=shutil.ignore_patterns(".git"))
    entry["source"] = "upstream"
    entry["commit"] = sha
    entry["installed_at"] = now_utc
    updated += 1
    print(f"UPDATED:    {name} ({old_sha} -> {sha})")

manifest_path.write_text(json.dumps({"installed_skills": entries}, indent=2) + "\n")
print(f"Done. {updated} skill(s) updated.")
PYEOF
