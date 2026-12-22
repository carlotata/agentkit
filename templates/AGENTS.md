# Agent Instructions (Strictly Local & Organization-Safe)

> Single canonical project entry point (keep under ~200 lines). All local agent files live inside `.agents/` and are excluded via `.git/info/exclude` (never committed, never pushed, never added to `.gitignore`). Do **not** duplicate rules into `CLAUDE.md`.

## Step 0: Session-start orientation (Git & code are truth, docs are claims)

Before planning or editing in any new chat or after compaction:
1. Check live repo state first: read `.agents/RECENT_STATE.md` (if present) or run `git status --short && git log --oneline -10`.
2. Compare `HEAD` against `.agents/STATE.json` (`last_verified_commit`).
3. If `HEAD` moved past `last_verified_commit` or uncommitted changes exist, **trust Git and actual code over any Markdown doc**. Reconcile what changed and refresh `.agents/STATE.json` before proposing work.
4. Never assume "nothing changed since last chat."

## Organization-safe local-only rule

- **NEVER** `git add`, `git add -f`, commit, or push `.agents/`, `.claude/skills/`, `.gemini/skills/`, `.cursor/rules/local-agents.mdc`, local-only `AGENTS.md`, or installer `.zip` archives.
- **NEVER** modify the team's tracked `.gitignore` for personal agent files; local exclusions belong strictly in `.git/info/exclude`.

## Start of every task (Mandatory Skill-Execution Gate)

1. Identify the exact outcome, scope mode (targeted vs. Full-Scope), and affected files.
2. **MANDATORY SKILL LOAD (Automatic — do NOT wait for the user to say "use the installed skill"):**
   - Check the **Installed Skills (Auto-Generated)** table below before writing or editing code.
   - Immediately read the full `SKILL.md` of **every** installed skill whose trigger matches the current task.
   - At the start of your plan or execution, state `Active skills: <skill-1>, <skill-2>` (or `Active skills: none`) and follow their rules throughout the task.
3. Inspect relevant existing code and conventions first; never invent APIs, stack choices, or credentials.
4. Preserve working behavior, approved design tokens, and existing architecture unless asked to change them.
5. Keep targeted fixes clean and minimal without speculative extras. For broad requests (`"update everything"`, `"sync everywhere"`, etc.), follow **Full-Scope Mode** below instead.

## Full-Scope / "Update Everything" Mode

When the user says **"update everything"**, **"sync everywhere"**, **"update all"**, **"full update"**, or asks to propagate a rename, feature, pricing, copy, design, or flow change across the project:
- **NEVER** collapse the request into a single file or one component.
- **Mandatory Surface Sweep**: Use `planning-with-files` (if installed) to track a repo-wide checklist after grepping every applicable surface:
  1. **Core code & logic**: components, hooks, state, services, API routes, types, config, constants.
  2. **All UI pages & views**: landing pages, dashboards, detail/settings pages, navigation, headers, footers, empty/error states.
  3. **Modals, dialogs, drawers, toasts & tooltips**: every overlay or confirmation flow referencing the changed concept.
  4. **Onboarding, tours, checklists & help/FAQ**: first-run flows, walkthroughs, banners, help modals.
  5. **User-facing text, labels, metadata & SEO**: copy strings, headings, titles, meta descriptions, OG tags, i18n/locale files.
  6. **Docs & repo text**: `README.md`, `docs/`, `CHANGELOG.md`, inline guides, and `.agents/docs/` (if stale).
  7. **Tests & fixtures**: unit, integration, and E2E assertions/snapshots.
- **Completion Gate**: Update every matching surface found, report a compact surface-by-surface checklist (`Updated` or `N/A — none found`), and run verification commands before claiming done.

## Installed Skills (Auto-Generated)

<!-- BEGIN INSTALLED SKILLS -->
Run `scripts/setup.sh --project . --prune` (or `scripts/setup.ps1 -ProjectRoot . -Prune`) to auto-populate this table with the cherry-picked skills installed for this repository.
<!-- END INSTALLED SKILLS -->

## Task routing (docs & roles)

| Trigger / Task | Read or Load |
|---|---|
| New chat / session resume / status check | `.agents/RECENT_STATE.md` + `.agents/STATE.json` + `git status --short` |
| New project, unclear requirements, major scope change | `.agents/docs/PROJECT_DISCOVERY.md` + `grill-me`; update `.agents/docs/PROJECT_BRIEF.md` after agreement |
| Existing repo assessment, onboarding, modernization | `.agents/docs/PROJECT_AUDIT.md` |
| Reorganize messy folders or map multi-stage workflows (ICM) | `.agents/roles/workspace-restructure.md` + `.agents/docs/CONTEXT_TEMPLATE.md` |
| UI, UX, visual design, frontend interaction | Relevant sections of `.agents/docs/DESIGN.md` + matching installed UI/browser skills above |
| Server, API, database, auth, security | Relevant sections of `.agents/docs/BACKEND.md` + matching installed backend/security skills above |
| Git status, branching, staging, **commit, push, and version bump** | `.agents/docs/GIT.md` (follow its Version Bump, Commit & Push workflow verbatim) |
| Bounded specialist delegation or pre-merge review | Matching file under `.agents/roles/` |

## Implementation, verification & session clock-out

- Reproduce bugs before fixing; if a fix fails 3 times in a row, stop patching symptoms and re-examine the root architecture.
- **Iron Law**: Never claim tests, lint, type checks, or builds pass without running them and observing fresh passing output in the same turn.
- **Session clock-out**: After completing verified work, update `.agents/STATE.json` (`last_verified_commit`, `last_verified_at`, `active_task`, `open_blockers`) and run `bash .agents/scripts/refresh-state.sh` (if present) so the next chat starts from verified ground truth.
- Never expose secrets or run production migrations, destructive data commands, or cloud provisioning without explicit approval.
- Read `.agents/docs/GIT.md` before Git operations; never force-push, reset, or commit without explicit authorization.
- Keep prose concise and direct; never abbreviate code, diffs, commands, error messages, or security warnings.

## Specialist roles

Use native subagents only if the host harness supports them; otherwise perform the role in the main agent. Never claim a delegation occurred if it did not.
