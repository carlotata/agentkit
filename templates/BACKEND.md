# Backend, API, Database, and Operations

> Record the actual architecture. Verify repository facts; mark proposals as recommendations until approved.

## Status
- Status: Draft / Approved
- Last reviewed:

## Current architecture
- Runtime/framework:
- Application boundaries:
- API style and conventions:
- Background jobs/events:
- External services:
- Hosting/deployment:

## Data
- Database and version:
- Data ownership:
- Entities and relationships:
- Constraints and indexes:
- Retention/deletion:
- Backup and restore:
- Migration tooling and policy:

## API contracts
- Authentication:
- Authorization:
- Validation:
- Error format:
- Pagination/filtering:
- Rate limiting:
- Versioning:

## Security and privacy
- Secrets management:
- Session/token handling:
- Access control:
- Input validation and output encoding:
- Logging and sensitive-data redaction:
- Threats and abuse cases:
- Privacy/compliance requirements:

## Reliability and operations
- Environments:
- Observability/logging/metrics:
- Health checks:
- Retry/idempotency:
- Timeouts:
- Incident/recovery process:
- Performance expectations:

## Change safeguards
- Inspect current schema and call sites before changing contracts.
- Propose schema changes and migration/rollback plans before execution.
- Never place secrets in source control or logs.
- Never run production migrations, destructive data operations, or cloud provisioning without explicit approval.
- Use least privilege and validate authorization on the server.
- Add tests for permissions, validation, failure paths, and data integrity.

## Approved decisions and open questions
| Item | Status | Rationale / evidence |
|---|---|---|
| | | |
