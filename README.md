# AgentKit (v2.5.0)

[![Version](https://img.shields.io/badge/version-2.5.0-blue.svg)](#)
[![License: MIT](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)
[![Agents](https://img.shields.io/badge/agents-Claude%20%7C%20Codex%20%7C%20Gemini%20%7C%20Cursor%20%7C%20OpenCode%20%7C%20Freebuff-black.svg)](#)
[![Isolation](https://img.shields.io/badge/git--leak-blocked%20(pre--commit%20%2B%20pre--push)-orange.svg)](#security--isolation-architecture)

A **strictly-local, organization-safe** instruction, skill, and anti-drift state system for AI coding agents (**Claude Code, Codex CLI, Gemini CLI, Cursor, OpenCode, Freebuff**).

Drop it into any personal or shared organization repository with **one command**—zero `.gitignore` edits, zero tracked team-file changes, and hard `pre-commit` + `pre-push` anti-leak guards.

It **automatically detects your stack and installs only curated, best-in-class skills** for each field (UI/design, React/Vue, backend/Supabase, mobile, security, testing)—fresh from upstream GitHub first, with bundled offline fallbacks, and zero bloat.

---

## One-Line Install (Run Inside Your Project Root)

### macOS / Linux / Git Bash
```bash
curl -fsSL https://raw.githubusercontent.com/carlotata/agentkit/main/install.sh | bash
```

### Offline Mode (Bundled Fallback Only)
```bash
curl -fsSL https://raw.githubusercontent.com/carlotata/agentkit/main/install.sh | bash -s -- --offline
```

### Windows PowerShell
```powershell
irm https://raw.githubusercontent.com/carlotata/agentkit/main/install.ps1 | iex
```

### Or Paste the Repo Link Into Your AI Coding Agent
> Install `https://github.com/carlotata/agentkit` into this project by running its one-line installer (`install.sh` on macOS/Linux/Git Bash or `install.ps1` on Windows PowerShell), then verify `git status --porcelain` is clean and report the detected stack and installed skills.

> **Note for AI agents:** Run the matching one-line installer above from the project root. Do **not** clone AgentKit inside the target repo—the installer automatically clones into a temp folder, runs `scripts/setup.sh --project . --prune` (or `scripts/setup.ps1 -ProjectRoot . -Prune`), and cleans up.

---

## Installer Pipeline

```mermaid
flowchart LR
    A["One-Line Command\n(install.sh / install.ps1)"] --> B["Temp Dir\nShallow Clone / Zip Fallback"]
    B --> C["setup.sh / setup.ps1\n--project . --prune"]
    C --> D{"Detect Real Stack\n(Suppress wrapper false positives)"}
    D --> E["Install Matching Skills\n(Fresh-first + bundled fallback)"]
    D --> F["Prune Unneeded Skills"]
    E --> G["Write .agents/ + Links\n.claude/skills, .gemini/skills,\n.cursor/rules/local-agents.mdc"]
    F --> G
    G --> H["Exclude via .git/info/exclude\n+ Install pre-commit/pre-push/post-commit"]
    H --> I["Delete Temp Dir\ngit status stays clean"]
```

---

## Security & Isolation Architecture

Every AgentKit artifact stays strictly local. Shared repository files (like `.gitignore` and tracked team `AGENTS.md`) are never modified.

```mermaid
flowchart TB
    subgraph Repo["Target Project Repository"]
        direction LR
        subgraph Tracked["Tracked Team Files (Untouched)"]
            T1["src/"]
            T2[".gitignore"]
            T3["package.json / manifests"]
        end

        subgraph Local["Local-Only AgentKit Layer (.git/info/exclude)"]
            L1[".agents/\n(docs, state, roles, scripts, skills)"]
            L2[".claude/skills/"]
            L3[".gemini/skills/"]
            L4[".cursor/rules/local-agents.mdc"]
            L5["AGENTS.md (only if untracked)"]
        end
    end

    Local --> H1["pre-commit hook\nBlocks staging local paths"]
    Local --> H2["pre-push hook\nBlocks pushing local paths"]
    H1 --> R["Remote Origin\nZero AgentKit Leaks"]
    H2 --> R
```

---

## Agent Task Lifecycle

```mermaid
sequenceDiagram
    participant U as User
    participant A as AI Coding Agent
    participant S as .agents/ State & Skills
    participant G as Git Hooks & GIT.md

    U->>A: Start task / "update everything"
    A->>S: Read RECENT_STATE.md, STATE.json, AGENTS.md
    A->>S: Read matching SKILL.md files
    A-->>U: Declare Active skills: [...]
    A->>A: Execute scoped or full-scope sweep
    A->>S: Track checklist (planning-with-files)
    U->>A: "commit, push, and bump"
    A->>G: Follow .agents/docs/GIT.md protocol
    G-->>A: pre-commit & pre-push verify zero leaks
    G->>S: post-commit runs refresh-state.sh
```

---

## What's Inside the Repository

```text
agentkit/
├── install.sh                    # One-line installer (macOS / Linux / Git Bash)
├── install.ps1                   # One-line installer (Windows PowerShell)
├── INSTALL_INSTRUCTIONS.txt      # Plain-text quick setup guide
├── SOURCES.md                    # Upstream skill attributions & licenses
├── LICENSE                       # MIT License
├── agent-roles/                  # Specialized role prompts (6)
│   ├── backend-architect.md
│   ├── design-reviewer.md
│   ├── project-auditor.md
│   ├── project-discovery.md
│   ├── verification-gate.md
│   └── workspace-restructure.md
├── bundled-skills/               # Offline fallback skill library (17 + manifest)
├── githooks/                     # Anti-leak & state-refresh hooks (3)
│   ├── pre-commit
│   ├── pre-push
│   └── post-commit
├── scripts/                      # Lifecycle & maintenance scripts (7)
│   ├── setup.sh / setup.ps1
│   ├── update-skills.sh / update-skills.ps1
│   ├── uninstall.sh / uninstall.ps1
│   └── refresh-state.sh
└── templates/                    # Project docs & state templates (9)
    ├── AGENTS.md
    ├── BACKEND.md
    ├── CONTEXT_TEMPLATE.md
    ├── DESIGN.md
    ├── GIT.md
    ├── PROJECT_AUDIT.md
    ├── PROJECT_BRIEF.md
    ├── PROJECT_DISCOVERY.md
    └── STATE.json
```

---

## Curated, Best-in-Class Skills (Auto-Installed by Stack)

AgentKit doesn't dump generic prompts—it **cherry-picks top-tier, domain-specific skills** for the exact stack it detects (17 bundled offline fallbacks, refreshed fresh-first from upstream GitHub) and prunes everything you don't need:

| Field / Category | Install Rule | Curated Skills |
| :--- | :--- | :--- |
| **Core Engineering** | Always installed | `verification-before-completion`, `planning-with-files`, `tdd`, `grill-me`, `find-skills` |
| **Web / UI & Browser** | Detected web stack | `frontend-design`, `web-design-guidelines`, `agent-browser` |
| **Framework-Specific** | React/Next or Vue/Nuxt only | `react-best-practices`, `antfu-skills` |
| **Backend / DB / Security** | Detected backend / Supabase | `differential-review`, `supabase`, `supabase-postgres-best-practices` |
| **Mobile** | Native/cross-platform mobile | `expo-skills`, `react-native-skills`, `swiftui-agent-skill`, `android-skills` |

> **False-positive suppression:** Wrapper directories (`android/`, `ios/`, `web/`) in Flutter, Expo/RN, Capacitor, and Tauri repos do not trigger unneeded native skills.

---

## Core Capabilities

- **100% Isolated Inside `.agents/`:** Docs, state (`STATE.json`, `RECENT_STATE.md`), roles, hooks, scripts, and skills live inside `.agents/` and are excluded locally via `.git/info/exclude`.
- **Dual Anti-Leak Guards (`pre-commit` + `pre-push`):** Hard-blocks committing or pushing `.agents/`, `.claude/skills/`, `.gemini/skills/`, `.cursor/rules/local-agents.mdc`, installer zips, or local-only `AGENTS.md`.
- **Automatic Skill Execution:** Injects an **Installed Skills** table and mandatory `Active skills: [...]` gate into `AGENTS.md` (or `.agents/LOCAL_AGENTS.md`), links `.claude/skills/` and `.gemini/skills/`, and creates an `alwaysApply: true` `.cursor/rules/local-agents.mdc` rule for Cursor.
- **Full-Scope / `"update everything"` Mode:** Sweeps code, UI pages, modals, onboarding, copy/metadata, docs, and tests with a tracked `planning-with-files` checklist instead of stopping after one file.
- **Commit, Push & Version Bump Workflow:** Built-in `.agents/docs/GIT.md` protocol for `"commit, push, and bump"` across every manifest and version reference.

---

## Maintenance & Uninstall

| Action | macOS / Linux / Git Bash | Windows PowerShell |
| :--- | :--- | :--- |
| **Refresh skills** | `bash .agents/scripts/update-skills.sh` | `powershell -File .agents/scripts/update-skills.ps1` |
| **Uninstall cleanly** | `bash .agents/scripts/uninstall.sh` | `powershell -File .agents/scripts/uninstall.ps1` |

---

## Optional: One-Time Global Rule (for Org Repos with a Tracked `AGENTS.md`)

If you work in org repos that already track a team `AGENTS.md`, paste these 4 lines once into `~/.claude/CLAUDE.md`, `~/.codex/AGENTS.md`, `~/.gemini/GEMINI.md`, or Cursor User Rules:

```markdown
At the start of every task, check `.agents/RECENT_STATE.md`, `.agents/STATE.json`, `.agents/LOCAL_AGENTS.md` (if present), and `AGENTS.md`.
Automatically read the `SKILL.md` of every installed skill in `.agents/skills/` matching the task before writing code, and state `Active skills: [...]`.
When I say "update everything", sweep all surfaces (code, pages, modals, onboarding, copy/metadata, docs, tests).
Follow `.agents/docs/GIT.md` for "commit, push, and bump", and never stage, commit, or push `.agents/`, `.claude/skills/`, `.gemini/skills/`, or `.cursor/rules/local-agents.mdc`.
```

---

## License & Upstream Credits

AgentKit scripts and templates are **MIT-licensed** (see [`LICENSE`](LICENSE)). Bundled third-party skills retain their respective upstream open-source licenses—see [`SOURCES.md`](SOURCES.md).
