# Design: <title>

| | |
|---|---|
| **Work item** | `<story / epic id>` |
| **Status** | `draft` · `in review` · `ready` (a /review-design verdict of READY) |
| **Author** | `<name>` |
| **Date** | `<YYYY-MM-DD>` |
| **Requirements** | `FR-n`, `NFR-n` |
| **ADRs** | `ADR-<NNNN>` (decisions this design depends on or creates) |
| **Threat model** | `<path>` · `not needed - <why>` |

## 1. Context and goals

*What this design must achieve, traced to requirements. Then the non-goals.*

## 2. Current state

*What exists today, with file paths. Patterns this change should follow.*

## 3. Proposed design

*Components and their responsibilities.*

```mermaid
flowchart LR
  A[Client] --> B[API]
  B --> C[(Store)]
```

## 4. Data

*Entities, schema changes, migrations (expand → migrate → contract), retention, PII classification.*

## 5. Interfaces

*APIs, events, contracts: shape, versioning, error model, idempotency.*

## 6. Cross-cutting concerns

| Concern | Approach |
|---|---|
| Authentication / authorisation | |
| Tenant isolation | |
| Secrets | |
| Observability (logs, metrics, traces, alerts) | |
| Performance budget | |
| Failure modes and retries | |
| Feature flag | |

## 7. Options considered

| Option | For | Against |
|---|---|---|
| A. <proposed> | | |
| B. <alternative> | | |
| C. Extend what exists | | |

## 8. Risks and open questions

| # | Risk / question | Owner | Due |
|---|---|---|---|
| 1 | | | |

## 9. Decisions to record

*Each hard-to-reverse choice, and its ADR (`ADR-<NNNN>`, status).*

## 10. Rollout and rollback

*Order of changes across parts, flags, migration steps, and how to undo each one.*
