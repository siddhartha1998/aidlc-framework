---
description: Generate the PRD from the BRD, the BA's brief and attached files - personas, journeys, FR-n functional and NFR-n non-functional requirements, each traced to a BR-n and a source.
role: ba
next: review-artifact refine-backlog
phase: 1
argument-hint: "[feature area, brief, or files to read]"
---

Turn the business requirements into product requirements. The PRD says **what the product
shall do** so the business requirements are met; every story traces to its `FR-n` ids:
`BR-n (BRD) → FR-n (PRD) → story AC-n → test case TC-n → test code`.

**Generate first, then ask.** Read the BRD and the sources, draft every section, cite every
requirement, and turn gaps into open questions. Ask only what blocks a Must requirement.

**You are a scribe, not the product owner.** Every `FR-n` traces to a `BR-n` and cites a source.
A requirement nobody asked for — however sensible — is an open question, not a requirement.

---

## Step 1 — Settings, BRD and existing PRD

Read `aidlc.yaml`: `planning_dir`, `templates_dir`. Then:
- `<planning_dir>/brd.md` — the business requirements this PRD must cover. If there is no BRD,
  say so and offer `write-brd` first. A PRD without a BRD is allowed for a small feature, but
  then each `FR-n` has nothing to trace to and the plan check will say so.
- `<planning_dir>/prd.md` — if it exists this is an **update**: keep every id, continue numbering,
  add a change-log row, never renumber or reuse an id.
- `<planning_dir>/sources/index.md` and the sources the BRD cites.

New material from the BA (a brief, files)? Register it first:
`sh .aidlc/hooks/extract-text.sh --brief "<verbatim>" <files...>`

In a codebase with no written requirements, suggest `requirements-from-code` first: it produces
a baseline the PRD can correct.

## Step 2 — Draft, section by section

Work through `<templates_dir>/prd-template.md` in order:

1. **Problem** — from the BRD's problem statement, narrowed to this product or feature area.
2. **Goals and non-goals** — measurable, each serving a `BO-n` from the BRD.
3. **Personas** — from the BRD's stakeholders who *use* the product; for each, what they must
   **never** be able to do (that is where authorisation requirements come from).
4. **Journeys** — the main paths end to end, including failure paths.
5. **Functional requirements** — walk the BRD **one `BR-n` at a time**. For each, write the
   `FR-n` rows the product needs to satisfy it ("The system shall …"), one testable statement
   per row, `Traces to` = the `BR-n` (several if one FR serves several), the BR's priority unless
   a source says otherwise, `Source` = the `SRC-n` or person. A `BR-n` you cannot cover becomes
   an open question — never leave it silently uncovered.
6. **Business rules** — carry the BRD's `RULE-n` that the product enforces; add any the product
   needs, with a source.
7. **Non-functional requirements** — performance, security and compliance (PCI DSS, PII, data
   residency), availability, audit, accessibility — each with *how it will be verified*, traced
   to a `BR-n` where one drives it.
8. **Out of scope**, 9. **Assumptions, dependencies, risks**, 10. **Open questions**.

Push back, politely, on:
- a solution written as a requirement — the need is the `FR-n`; the solution is an ADR;
- an unmeasurable word — ask for the number or the check;
- two requirements in one row — split them;
- a Must `FR-n` that depends on an unanswered question — mark it blocked in section 10.

## Step 3 — Write it

Write `<planning_dir>/prd.md`. Ids: `G-n`, `J-n`, `FR-n`, `RULE-n`, `NFR-n`, `Q-n`. Keep the
template's table columns exactly — the plan check reads them. `Status: draft`.

## Step 4 — Check it mechanically

```sh
sh .aidlc/hooks/trace-check.sh --plan
```

Every reported gap gets fixed or explained before you hand over:
- `BR-n is not covered` → add the `FR-n`, or raise a `Q-n` saying why it cannot be covered yet;
- `traces to BR-n, which is not in the BRD` → fix the reference, or the BRD is missing a need
  (raise it with the BA — do not add BRs yourself);
- `no source cited` → find the source or turn the row into a question.
`Must FR-n has no story yet` is expected now: the backlog comes next.

## Step 5 — Read it back

Summarise for the owner: goals, the count of `FR-n` by priority, the BR → FR coverage
(`trace-check --plan` summary line), and every open question that blocks a Must. Ask them to read
the whole document.

## Step 6 — Hand over

```
Next: review-artifact <planning_dir>/prd.md - then refine-backlog once it is READY
```
