---
description: Choose a framework, library, database or cloud service with evidence — requirements-weighted comparison, a proof-of-concept plan, licence and security checks — and record the choice as an ADR.
role: arch
next: write-adr
phase: 2
argument-hint: "<what is being chosen, e.g. 'message broker' | 'state management for the Angular app'>"
---

Pick a technology for reasons that will still make sense in two years, and write those reasons
down. Popularity, novelty and "we used it last job" are inputs, not reasons.

**The choice is a person's; the agent prepares it.** Never add the dependency yourself as part of
this workflow — the outcome is a decision record, not a commit.

---

## Step 1 — The need

Read `aidlc.yaml` (`stacks`, `frameworks`, `adr_dir`, `templates_dir`) and the requirements that
drive the choice (`FR-n` / `NFR-n`, the story or design). Ask, and play back:

1. What problem must it solve, and what is out of scope?
2. Hard constraints: runtime and stack (`stacks`), hosting (Azure, on-prem), licence policy,
   data residency, compliance (PCI DSS for card data), budget, team skills.
3. What exists today — search the codebase and the accepted ADRs. Extending what is already in
   use is always an option.

## Step 2 — Criteria and weights

Agree 5–8 criteria **before** looking at candidates, each with a weight (1–5). Typical:
fit to requirements · operational cost · team familiarity · maturity and maintenance (release
cadence, open issues, bus factor) · security record (CVE history, `dep_scan` results) · licence ·
performance against the NFR · lock-in and exit cost.

## Step 3 — Candidates

Two to four real candidates, plus **extend what exists**, plus **build it** when that is plausible.
For each: verify it exists and is maintained (latest release date, licence) — do not rely on
memory for versions or features; say "unverified" where you could not check.

Score each criterion 1–5 with a one-line reason; show the weighted total. A close total means the
weights decide — say which weight is doing the work.

## Step 4 — Proof of concept

For the top one or two: the smallest spike that would prove or kill the choice (the riskiest
criterion first), with a time box and a pass/fail signal. Suggest it as a research item
(`research/<ID>-<slug>` branch) rather than running it here.

## Step 5 — Record

Write an ADR with `/write-adr` (status `Proposed`): the context, the options table with the
weighted scores, the recommendation, consequences (new dependencies, skills, cost) and the
**reopen signal**. Link it from the design and the story (`ADR-<NNNN>`).

## Step 6 — Hand over

```
Recommendation: <option> (score <n> vs <n>) - ADR-<NNNN> Proposed
Next: PoC <research id> if the risky criterion is unproven, then the deciders accept the ADR
```
