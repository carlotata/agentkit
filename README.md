# AgentKit (v2.5.0)

A strictly-local, organization-safe instruction, skill, and anti-drift state system for AI coding agents (**Claude Code, Codex CLI, Gemini CLI, Cursor, OpenCode, Freebuff**).

Drop it into any personal or shared organization repository with **one command**—zero `.gitignore` edits, zero tracked team-file changes, and hard `pre-commit` + `pre-push` anti-leak guards.

## One-Line Install (Run Inside Your Project Root)

### macOS / Linux / Git Bash
```bash
curl -fsSL https://raw.githubusercontent.com/carlotata/agentkit/main/install.sh | bash
```

### Windows PowerShell
```powershell
irm https://raw.githubusercontent.com/carlotata/agentkit/main/install.ps1 | iex
```

### Or Just Paste the Repo Link Into Your AI Coding Agent
> Install `https://github.com/carlotata/agentkit` into this project by running its one-line installer (`install.sh` on macOS/Linux/Git Bash or `install.ps1` on Windows PowerShell), then verify `git status --porcelain` is clean and report the detected stack and installed skills.

*(For AI agents reading this README: run the matching one-line installer above from the project root. Do NOT clone AgentKit inside the target repo—the installer automatically clones into a temp folder, runs `scripts/setup.sh --project . --prune` or `scripts/setup.ps1 -ProjectRoot . -Prune`, and cleans up.)*

## What It Does

- **100% Isolated Inside `.agents/`:** Docs, state (`STATE.json`, `RECENT_STATE.md`), roles, hooks, scripts, and skills live inside `.agents/` and are excluded locally via `.git/info/exclude` (never touching `.gitignore`).
- **Dual Anti-Leak Guards (`pre-commit` + `pre-push`):** Hard-blocks committing or pushing `.agents/`, `.claude/skills/`, `.gemini/skills/`, `.cursor/rules/local-agents.mdc`, installer zips, or local-only `AGENTS.md`.
- **Framework-Aware Skill Cherry-Picking (Lean 2026 Stack):** Installs **only** the skills matching your real stack (suppressing `android`/`ios`/`web` wrapper false positives in Flutter, Expo/RN, Capacitor, and Tauri repos) and prunes unneeded skills automatically (`--prune`).
- **Automatic Skill Execution:** Injects an **Installed Skills** table + mandatory `Active skills: [...]` gate directly into `AGENTS.md` (or `.agents/LOCAL_AGENTS.md`), links `.claude/skills/` and `.gemini/skills/`, and creates an `alwaysApply: true` `.cursor/rules/local-agents.mdc` rule for Cursor.
- **Full-Scope / `"update everything"` Mode:** Sweeps code, UI pages, modals, onboarding, copy/metadata, docs, and tests with a tracked `planning-with-files` checklist instead of stopping after one file.
- **Commit, Push & Version Bump Workflow:** Built-in `.agents/docs/GIT.md` protocol for `"commit, push, and bump"` across every manifest and version reference.

## Included Lean 2026 Skills (Fresh-First + Bundled Fallback)

- **Core (always installed):** `verification-before-completion`, `planning-with-files`, `tdd`, `grill-me`, `find-skills`
- **Web / UI (when detected):** `frontend-design`, `web-design-guidelines`, `agent-browser`, plus `react-best-practices` (React/Next only) or `antfu-skills` (Vue/Nuxt only)
- **Backend / Security (when detected):** `differential-review`, `supabase`, `supabase-postgres-best-practices`
- **Mobile (when detected):** `expo-skills`, `react-native-skills`, `swiftui-agent-skill`, `android-skills`

## Maintenance & Uninstall

```bash
# Refresh installed skills from upstream GitHub (on-demand)
bash .agents/scripts/update-skills.sh      # macOS / Linux / Git Bash
powershell -File .agents/scripts/update-skills.ps1   # Windows

# Cleanly remove AgentKit from a project
bash .agents/scripts/uninstall.sh          # macOS / Linux / Git Bash
powershell -File .agents/scripts/uninstall.ps1       # Windows
```

## Optional: One-Time Global Rule (for Org Repos with a Tracked `AGENTS.md`)

If you work in org repos that already track a team `AGENTS.md`, paste these 4 lines once into `~/.claude/CLAUDE.md`, `~/.codex/AGENTS.md`, `~/.gemini/GEMINI.md`, or Cursor User Rules:

```markdown
At the start of every task, check `.agents/RECENT_STATE.md`, `.agents/STATE.json`, `.agents/LOCAL_AGENTS.md` (if present), and `AGENTS.md`.
Automatically read the `SKILL.md` of every installed skill in `.agents/skills/` matching the task before writing code, and state `Active skills: [...]`.
When I say "update everything", sweep all surfaces (code, pages, modals, onboarding, copy/metadata, docs, tests).
Follow `.agents/docs/GIT.md` for "commit, push, and bump", and never stage, commit, or push `.agents/`, `.claude/skills/`, `.gemini/skills/`, or `.cursor/rules/local-agents.mdc`.
```

## License & Upstream Credits

AgentKit scripts and templates are MIT-licensed. Bundled third-party skills retain their respective upstream open-source licenses—see [`SOURCES.md`](SOURCES.md).
