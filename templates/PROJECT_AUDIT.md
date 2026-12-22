# Existing Project Audit Protocol

Use this when working in an existing repository, onboarding to an unfamiliar codebase, or assessing modernization opportunities.

## Core rule

Inspect before changing. Do not treat an existing product as a greenfield project.

## Inspection sequence

1. Confirm repository root and inspect Git status without modifying it.
2. Inspect top-level structure and relevant package/project manifests.
3. Read existing instructions and project documentation.
4. Identify framework, language, runtime, build tooling, test tooling, and deployment hints from actual files.
5. Trace the code paths relevant to the requested feature or issue.
6. Inspect design tokens, shared components, routing, state management, API clients, data models, and auth boundaries only when relevant.
7. Run safe, relevant checks if appropriate; do not run destructive scripts or production operations.
8. Search for existing TODOs, duplicate implementations, dead paths, and known failure points only when relevant to the request.

## Evidence discipline

For every important finding, label it:
- **Verified** — directly supported by repository files or commands.
- **Likely** — strong evidence but not conclusive.
- **Unknown** — cannot be established from available evidence.

Cite file paths and symbols/sections in the audit. Do not invent undocumented behavior.

## Audit dimensions

Choose dimensions relevant to the requested work:
- Product purpose and current functionality
- Architecture and module boundaries
- UX, accessibility, responsive behavior, and consistency
- Frontend performance and maintainability
- Backend/API design
- Data model and migrations
- Authentication, authorization, validation, and security
- Testing, observability, deployment, and operations
- Documentation and developer experience

## Ask only material questions

After inspection, ask the user only about gaps that cannot be resolved from the repository and materially affect the recommendation or implementation. Ask one question per turn.

## Deliverable

Create or update `.agents/docs/PROJECT_AUDIT.md` with:
- Repository snapshot and date
- Verified stack and architecture
- Existing behavior and important conventions
- Strengths worth preserving
- Issues and risks, prioritized by impact
- Unknowns and assumptions
- Recommended improvements, separated into quick wins and larger work
- Proposed implementation sequence

Do not turn the audit into an exhaustive inventory of every file.

## Approval gate

Present the key findings and a prioritized plan. Do not make broad refactors, redesigns, schema changes, dependency migrations, or infrastructure changes until the user approves them. A narrowly scoped fix explicitly requested by the user may proceed after appropriate inspection.
