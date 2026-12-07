## SQL (migrations, procedures, analytics)

| | Tool | Enforced at |
|---|---|---|
| Lint + format | SQLFluff (`.sqlfluff`; set the `dialect` your database uses) | end of agent turn, commit, PR |
| Migrations | the application's migration tool (EF Core, Flyway, Liquibase, Alembic, dbt) | PR |

### Style
- Upper-case keywords and `snake_case` identifiers (or the existing schema's convention, recorded in an ADR).
- Name columns explicitly. No `SELECT *` in application queries or views.
- One logical change per migration. Migrations are immutable once merged: fix forward with a new one.

### Safety
- Dynamic SQL in procedures uses parameters (`sp_executesql @sql, N'@p int', @p`), never concatenation.
- Grant least privilege per role. No `GRANT ALL`, and no application login with schema-owner rights.
- Destructive changes (`DROP`, column removal, type narrowing) are split into expand/contract steps across
  releases, and the PR states the rollback.
- Large-table changes state the lock or online strategy and the expected duration.

### Testing
- Migrations are applied to a disposable database in CI (up, and down where supported).
- Data-quality tests (dbt tests / constraints) are tagged with the story: `-- PAY-12:AC-2`.

### Review checklist
- [ ] The migration is reversible, or the rollback plan is written in the PR.
- [ ] Indexes exist for new foreign keys and query predicates.
- [ ] No PII copied into new tables, logs or analytics without a documented purpose.
- [ ] Dialect-specific features are deliberate (the multi-provider parity check, if the product supports several databases).
