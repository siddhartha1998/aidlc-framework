---
description: Write the technical design for a story, epic or system change — context, components, data, interfaces, cross-cutting concerns and risks — before code, so reviewers argue about boxes rather than pull requests.
role: arch
next: review-design write-adr threat-model
phase: 2
argument-hint: "<story or epic id | feature name>"
---

Turn approved requirements into a design that a developer (or an agent) can build without
inventing architecture on the way. A design is the cheapest place to be wrong: changing a box
costs a conversation, changing merged code costs a sprint.

**The architecture is a person's; the agent drafts it.** Lay out options and trade-offs honestly
and mark every choice the architect has not confirmed as `PROPOSED`.

---

## Step 1 — Settings and inputs

Read `aidlc.yaml` (`planning_root`, `work_dir`, `planning_dir`, `templates_dir`, `adr_dir`,
`high_risk_paths`, `stacks`, `parts`). Then read, in this order:

1. the requirement: `<work_dir>/<ID>/story.md` (or the epic's stories), the PRD's `FR-n` / `NFR-n`
   in `<planning_dir>`;
2. the existing architecture: every ADR in `adr_dir` (status `Accepted`), `AGENTS.md`
   (non-negotiable rules), the memory file's Gotchas;
3. the code the change lands in — search it. A design that ignores the code's existing patterns
   is a rewrite proposal.

If the requirement has no acceptance criteria or open questions block it, stop and say which —
the design would only encode a guess.

## Step 2 — Scope: does this need a design?

Needs one: a new service, module or integration; a data-model change; a public API or event
contract; anything in `high_risk_paths`; a change across parts (backend + frontend) or teams;
an NFR (performance, availability, tenancy) the current design does not already meet.

Does not: a change inside one component following an existing pattern. Say so, name the pattern
and the file that shows it, and stop.

## Step 3 — Draft the design

Write `<work_dir>/<ID>/design.md` (story or epic) or `<planning_dir>/design-<slug>.md` (system)
from `<templates_dir>/design-template.md`. Fill every section; write "none" where truly none:

1. **Context and goals** — the `FR-n` / `NFR-n` it serves, and the non-goals.
2. **Current state** — what exists today, with file paths.
3. **Proposed design** — components and responsibilities; a diagram in Mermaid
   (`flowchart` or `sequenceDiagram`) for anything with more than two moving parts.
4. **Data** — entities, schema changes, migrations (expand → migrate → contract, never a breaking
   change in one release), retention, PII classification.
5. **Interfaces** — APIs, events, contracts: shape, versioning, error model, idempotency.
6. **Cross-cutting** — security (authn/authz, tenant isolation, secrets), observability (logs,
   metrics, traces), performance budget, failure modes and retries, feature flags.
7. **Options considered** — at least two real ones plus "extend what exists", with for/against.
8. **Risks and open questions** — each with an owner.
9. **Decisions to record** — every choice that is hard to reverse becomes an ADR (Step 4).
10. **Rollout** — order of changes across parts, flags, migration steps, how to roll back.

Use only libraries, services and APIs that exist in this codebase or that you have verified
exist. Mark anything new as a dependency decision for Step 4.

## Step 4 — Decisions and threats

- Each hard-to-reverse choice → `/write-adr` (status `Proposed` until the deciders accept it).
  Name the ADRs in the design's section 9 **and in the story** (`ADR-<NNNN>`) — the CI design
  check (`design_mode`) looks for that link when the change touches `high_risk_paths`.
- Scope touches `high_risk_paths`, payments, auth or personal data → `/threat-model <ID>`.
- A new framework, database or major library → `/tech-stack-decision`.

## Step 5 — Hand over

```
Design: <path>   ADRs: <list or none>   Threat model: <path or not needed - why>
Next: /review-design <path> - then the developer runs /start-work <ID>
```
