# Git Workflow

## Before any operation
- Inspect `git status --short --branch`.
- Inspect relevant diffs before staging.
- Identify user changes and preserve them.
- Never assume the current branch or remote.
- Confirm ZERO local-only agent files (`.agents/`, `.claude/skills/`, `.cursor/rules/local-agents.mdc`, installer `.zip`, or untracked local `AGENTS.md`) are staged or tracked.

## Commit convention
Use Conventional Commits:

`type(scope): concise imperative summary`

Common types:
- `feat`: user-facing capability
- `fix`: bug fix
- `docs`: documentation
- `style`: formatting only, no behavior change
- `refactor`: code restructuring without intended behavior change
- `perf`: performance improvement
- `test`: tests
- `build`: build tooling/dependencies
- `ci`: CI configuration
- `chore`: maintenance / release version bump
- `revert`: revert a prior change

Examples:
- `feat(auth): add password reset flow`
- `fix(api): validate missing account identifier`
- `chore(release): bump version to v1.4.2`

## Version Bump, Commit & Push ("commit, push, and bump")

When the user asks to **"commit, push, and bump"** (or *"bump and push"*, *"bump patch/minor/major and push"*, *"commit and bump"*):
1. **Check repo state & current version**: Run `git status --short --branch` and locate every version source in the repository.
2. **Determine bump level**: Use `patch` (`x.y.Z`) by default unless the user specifies `minor`, `major`, or an exact version (or the repo has a dedicated release/bump script in `package.json`/Makefile—prefer the repo's own script when present).
3. **Update EVERY version file consistently** (do not leave mismatched versions across manifests):
   - **Node / JS / TS**: `package.json` (and `package-lock.json` top-level version if tracked, or monorepo workspace packages if applicable).
   - **Expo / React Native**: `app.json` or `app.config.*` (`version`, plus increment `ios.buildNumber` and `android.versionCode` if present).
   - **Flutter**: `pubspec.yaml` (`version: X.Y.Z+BUILD` — bump semver and increment `+BUILD`).
   - **Android**: `build.gradle` / `build.gradle.kts` (`versionName` and increment `versionCode`).
   - **iOS**: `Info.plist` / `project.pbxproj` (`CFBundleShortVersionString` and increment `CFBundleVersion`).
   - **Python / Rust / Go**: `pyproject.toml`, `Cargo.toml`, or `__version__` constant.
   - **User-facing & Docs version references**: Any hardcoded app version constant, About/Settings/Footer version badge, or `CHANGELOG.md` entry (if the repo maintains one).
4. **Verify**: Run the project's fast checks from `.agents/STATE.json` (`verify_commands`) if code changed alongside the bump.
5. **Stage & Commit**:
   - Stage all intended work files plus the bumped version files (never `.agents/` or untracked local agent files).
   - Commit with a clear Conventional Commit message (e.g., `feat(ui): ... (vX.Y.Z)` or two clean commits: the work commit followed by `chore(release): bump version to vX.Y.Z` if the repo's `git log` separates release commits).
6. **Push (and Tag if applicable)**:
   - Push the current branch to its tracked remote (`git push`).
   - Create and push a version tag (`git tag vX.Y.Z && git push origin vX.Y.Z`) **only** if the repository already uses `v*` git tags (check `git tag --list | tail -n 5`) or the user explicitly asks to tag.
7. **Session clock-out**: Update `.agents/STATE.json` (`last_verified_commit`) and run `bash .agents/scripts/refresh-state.sh` (if present).

## Safe staging and commits
- Stage only files related to the requested change.
- Review staged diff before committing.
- Do not include secrets, generated artifacts, unrelated user edits, or local environment files.
- Do not commit unless the user requests it or the established workflow explicitly authorizes it.
- If asked to commit, propose a concise message and use the project's existing convention when it differs.

## Remote and history safety
- Never force-push, rewrite shared history, reset, clean, or discard user changes without explicit approval.
- Do not merge, rebase, pull, or push unless requested.
- Before synchronizing branches, inspect remotes, branch tracking, and working tree state.
- Explain the effect of potentially destructive commands before asking for approval.
