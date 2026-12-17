---
description: Architecture review of a design, ADR or pull request against the requirements, accepted ADRs and quality attributes — with a READY / READY_WITH_FIXES / NOT_READY verdict written next to it.
role: arch
next: start-work write-adr
phase: 2
argument-hint: "<design path | ADR path | PR number or branch>"
---

Review a design the way production will: under load, under attack, half-deployed and at 3 a.m.
The point is to find what the author missed while it is still cheap — not to approve.

Run the `architecture-reviewer` agent for an independent read when the agent supports
subagents; otherwise do the review below yourself, in order.

---

## Step 1 — What is being reviewed

- A **design** (`design.md`) or an **ADR** → review the document, then sample the code it touches.
- A **pull request / branch** → review the diff for architectural drift: does the code follow the
  design and the accepted ADRs? (Code-level review is `code-reviewer`'s job, not this one.)

Read `aidlc.yaml` (`adr_dir`, `high_risk_paths`, `work_dir`), every `Accepted` ADR, `AGENTS.md`
rules, the requirement (`story.md`, `FR-n` / `NFR-n`) and the threat model if one exists.

## Step 2 — Review, with evidence

Every finding cites the document section or `file:line`, and has a severity
(**BLOCKER** · **MAJOR** · **MINOR** · **NIT**):

1. **Fit** — does it meet each `FR-n` / `NFR-n` and acceptance criterion it claims? Which does it not?
2. **Consistency** — does it contradict an accepted ADR or an `AGENTS.md` rule without superseding
   it explicitly?
3. **Simplicity** — is there a component, abstraction or dependency no requirement needs?
   Would extending what exists do?
4. **Data** — migrations safe to run on a live system (expand/contract)? Tenant isolation? PII
   classified and retention stated? Who owns each entity?
5. **Interfaces** — versioned? Backward compatible? Error model and idempotency stated?
6. **Failure** — what happens when each dependency is slow or down? Retries bounded and
   idempotent? Partial failure leaves consistent state?
7. **Security** — authn/authz on every new entry point, secrets handling, trust boundaries; a
   `high_risk_paths` change without a threat model is a **BLOCKER**.
8. **Operability** — logs, metrics, traces, alerts, feature flag, rollback path.
9. **Decisions** — every hard-to-reverse choice recorded as an ADR and linked from the story.

## Step 3 — Verdict

- any **BLOCKER** → `NOT_READY`
- any **MAJOR** → `READY_WITH_FIXES`
- only MINOR / NIT, or nothing → `READY`

Write the review next to the artifact as `design-review.md` (or `<adr>-review.md`) from
`<templates_dir>/review-template.md`, with `artifact_type: design`. Keep earlier reviews — add the
new one with its own date. For a PR, post the findings as the PR comment instead, through the
connected tracker (MCP tools or the CLI) after the person confirms.

## Step 4 — Hand over

```
Verdict: <VERDICT> - <n> BLOCKER, <n> MAJOR
Next: <owner> resolves the findings, then /review-design again   |   /start-work <ID> - design is READY
```
