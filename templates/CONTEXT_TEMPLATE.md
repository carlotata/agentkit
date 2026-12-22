# Folder Context Contract (`CONTEXT.md`)

> Optional ICM-style contract for a complex feature module or multi-stage folder so an agent can orient in <1,500 tokens without scanning the entire repo. Skip for trivial folders. In shared/organization repos, keep personal notes inside `.agents/docs/` unless the team tracks `CONTEXT.md`.

## Purpose (One Folder, One Job)
- **Owns**: `<what this folder is responsible for>`
- **Does NOT own**: `<explicit boundary to prevent scope bleed>`

## Inputs & Outputs
- **Working inputs**: `` `<path/to/input>` ``
- **Reference inputs**: `` `.agents/docs/DESIGN.md` ``
- **Outputs / Entrypoint**: `` `<path/to/output_or_entrypoint>` ``

## Key Files
- `` `<file_1>` `` — `<1-line role>`
- `` `<file_2>` `` — `<1-line role>`

## Local Invariants & Verification
- **Rules**: `<e.g., pure functions only, zero network calls, strict schema validation>`
- **Verify command**: `<exact targeted test/typecheck command for this folder>`
