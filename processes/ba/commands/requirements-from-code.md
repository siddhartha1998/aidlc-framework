---
description: For an existing codebase, reverse-engineer a baseline PRD, a feature map and candidate memory entries from the code — every line marked "inferred — confirm" for the BA to correct.
role: ba
next: review-artifact write-prd
phase: 0-1
argument-hint: "[area or folder to start with]"
---

Give a brownfield project a requirements baseline without stopping delivery to write one by
hand. The code is the only complete description of what the system does today — but it
describes *what it does*, not *what it should do*. Everything this command writes is a
hypothesis for a person to confirm.

**Mark every inferred statement `(inferred — confirm)`.** The value of this document is that the
BA can correct it quickly; its danger is that it gets read as the truth. A bug in the code will
appear here as a requirement unless someone looks.

---

## Step 1 — Settings and scope

Read `aidlc.yaml`: `planning_dir`, `templates_dir`, `memory_file`, `adr_dir`, the `stacks`, and
`AGENTS.md` / `README` for the project's own description. Ask which area to start with if the
codebase is large — a whole system at once produces a document nobody can check. A good first
area is one with upcoming work.

## Step 2 — Map the system

Read, do not run. Look for:

- **Entry points** — routes, controllers, API definitions (OpenAPI files), message consumers,
  scheduled jobs, CLI commands, UI routes and menus.
- **Domain model** — entities, database schema and migrations, enums and their values.
- **Rules** — validation, authorisation attributes or checks, state machines, calculations,
  configuration flags that change behaviour.
- **Integrations** — outbound HTTP clients, queues, payment or partner APIs.
- **Tests** — they often state intended behaviour better than the code; a test name is a
  requirement someone once wrote down.
- **Existing docs and ADRs** — they may be stale; note where code and doc disagree.

## Step 3 — Write the feature map

`<planning_dir>/feature-map.md`: one row per feature area.

| Area | What it does (user terms) | Entry points | Key rules | Data | Tests? | Confidence |
|---|---|---|---|---|---|---|

Confidence is `high` (tests and code agree), `medium` (code only), `low` (unclear or
contradictory). Low-confidence rows are the BA's priority.

## Step 4 — Write the baseline PRD

`<planning_dir>/prd.md` from `<templates_dir>/prd-template.md` (if one exists, write
`prd-baseline.md` instead and say so). Fill:

- **Functional requirements** as `FR-n` "The system shall …", one per observed behaviour, each
  with `Source` = `<file:symbol> (inferred — confirm)`. Leave `Traces to` empty: the business
  reasons are not in the code. The BA then runs `write-brd` with this PRD as a source, and links
  each `FR-n` to the `BR-n` it serves.
- **Business rules** with where they are enforced.
- **NFRs** only where the code shows them (timeouts, rate limits, encryption, audit logging).
- **Open questions** for every contradiction, dead-looking code path, magic number, or rule
  enforced in one place and not another. These are the most valuable output.

Status: `draft — baseline inferred from code on <date>`.

## Step 5 — Candidate memory and ADRs

List — do not write — candidate entries for `memory_file` (traps visible in the code: surprising
side effects, ordering dependencies, "never call X without Y") and candidate retrospective ADRs
(architecture decisions evident in the code: the database, the tenancy model, the auth scheme).
The team picks which to keep via `/remember` and `/write-adr`.

## Step 6 — Hand over

Summarise: areas mapped, requirement count by confidence, the open questions, and which
low-confidence areas need the BA first. Say plainly that this describes the code as it is,
bugs included.

```
Next: BA confirms or corrects the baseline, then /review-artifact <planning_dir>/prd.md
```
