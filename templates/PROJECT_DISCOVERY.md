# Project Discovery and Interview Protocol

Use this for a new project, a major product change, or when essential requirements are missing. For an existing repository, inspect it first using `.agents/docs/PROJECT_AUDIT.md`.

## Operating rules

- Interview the user conversationally, one focused question per turn.
- Do not send a giant questionnaire.
- Adapt later questions to earlier answers; do not ask what is already known.
- Explain why a question matters when it may not be obvious.
- Challenge contradictions, vague goals, unrealistic scope, and risky assumptions respectfully.
- Offer a recommendation with trade-offs when the user is unsure.
- Separate user-confirmed decisions from agent recommendations and unresolved questions.
- Do not silently convert assumptions into requirements.
- Do not start substantial coding until the user approves the brief and first implementation plan, unless explicitly instructed to proceed.

## First establish the situation

Determine whether this is:
1. A genuinely new project,
2. A new feature in an existing project, or
3. A redesign/modernization of an existing product.

If repository files are available, inspect them before asking questions already answered by the code or docs.

## Interview areas

Explore only what is relevant; do not mechanically ask every question.

### Product and users
- What problem is being solved?
- Who experiences the problem and who pays or makes decisions?
- What is the primary user outcome?
- What makes the product meaningfully different?
- What is explicitly out of scope?

### Business and success
- Business model, pricing, revenue or operating model where relevant.
- Primary conversion or success event.
- Constraints: budget, timeline, team, regulation, geography.
- How success will be measured.

### Experience and brand
- Core user journeys and highest-priority tasks.
- Brand personality, positioning, references, and anti-references.
- Accessibility, localization, responsive and device requirements.
- Existing brand assets and design decisions to preserve.

### Scope and behavior
- MVP features versus later phases.
- Roles, permissions, workflows, notifications, and edge cases.
- Integrations and external dependencies.
- Empty, loading, error, offline, and recovery behavior.

### Technical direction
- Existing or preferred framework and runtime.
- Hosting/deployment constraints.
- API and integration needs.
- Database, data ownership, retention, and migration needs.
- Authentication and authorization requirements.
- Reliability, performance, security, privacy, and compliance requirements.

### Delivery
- Team workflow and ownership.
- Testing expectations.
- Environments and release process.
- Documentation and handover expectations.

## Recommended interview flow

Ask one question, wait, then adapt. Start with the most consequential unknown, usually:

"What are you trying to build, who is it for, and what problem should it solve?"

Do not ask all three as separate questions if the user's initial description already answers some of them.

Prioritize questions by:
1. Product-defining uncertainty,
2. Scope and user journey,
3. Business constraints,
4. Design direction,
5. Technical and operational choices.

Avoid premature technical decisions before product needs are understood.

## Recommendations

When presenting options:
- Give 2–3 meaningful alternatives at most.
- Explain trade-offs in plain language.
- Recommend one and explain why.
- Identify costs or complexity the user may be overlooking.
- Ask the user to decide only where their preference or business context is genuinely needed.

## Deliverables before implementation

Prepare or update:
- `.agents/docs/PROJECT_BRIEF.md`: approved product goals, audience, value proposition, scope, user journeys, constraints, success measures, and decisions.
- `.agents/docs/DESIGN.md`: confirmed design direction and visual system, if UI is in scope.
- `.agents/docs/BACKEND.md`: confirmed technical architecture and data/security decisions, if backend is in scope.
- `.agents/docs/GIT.md`: repository collaboration and commit conventions where needed.

Mark each item as:
- **Confirmed** — explicitly agreed by the user or verified from authoritative project material.
- **Recommendation** — proposed by the agent, not yet approved.
- **Open question** — unresolved and consequential.
- **Out of scope** — intentionally excluded.

## Approval gate

Present:
1. Concise project brief,
2. MVP scope and exclusions,
3. Main user journeys,
4. Recommended architecture at an appropriate level,
5. Risks and unresolved questions,
6. Phased implementation plan.

Ask for explicit approval or corrections. After approval, implement the agreed first phase. If the user explicitly asks to skip the gate, comply within safe operational limits and state the assumptions.
