---
description: Four-lens review (Skeptic, Builder, Breaker, Tester) of a PRD, story, ADR, test plan or threat model, with a READY / READY_WITH_FIXES / NOT_READY verdict written next to the artifact.
role: all
next: write-story test-plan start-work
phase: 1-3
argument-hint: "<path to the artifact, or a work-item id>"
---

Review a planning artifact before anyone builds on it. A flaw found in a story costs a
conversation; the same flaw found in a pull request costs the code, the tests and the review.
This is the cheapest moment in the whole lifecycle to be strict.

You are reviewing a document you may well have drafted. Act as if you did not. Generated
documents read as finished whether or not they are — fluent prose is not evidence of a thought-
through requirement.

---

## Step 1 — Identify the artifact and its type

From the argument: a path, or a work-item id (then the artifact is `<work_dir>/<ID>/story.md`,
or bug.md / research.md). Read `aidlc.yaml` for `work_dir`, `planning_dir`, `adr_dir` and
`p1_min_acs`. Read the artifact in full.

Type: `prd` · `story` · `adr` · `test-plan` · `threat-model` · `other`. For a test plan, also
read the story it covers; for a story, also read the PRD requirement it names (`FR-n`), if any.

If your agent can run an independent read-only reviewer (a subagent), use the
`artifact-reviewer` agent for steps 2–3 and then check its findings yourself. If it cannot,
do steps 2–3 yourself, one lens at a time.

## Step 2 — Four lenses, one at a time

Go through the artifact four times. Do not merge the passes — each lens finds things the others
read straight past.

1. **Skeptic** — is this the right thing to build? Unstated assumptions, a missing "why",
   scope creep, a solution written as a requirement, a goal nobody could measure.
2. **Builder** — could a developer build exactly this without guessing? Ambiguous words
   ("fast", "secure", "appropriate"), missing data definitions, contradictions between sections,
   undefined states.
3. **Breaker** — how does it fail? Empty and huge inputs, permission denied, two users at once,
   the upstream system down, retries and duplicates, abuse by a malicious user, another tenant's
   data.
4. **Tester** — can each claim be proved by someone who did not write it? Is every criterion
   observable? Does every `AC-n` have a clear pass/fail? Does each test case trace to something?

For each finding record: severity, lens, where (section / AC id / line), the finding, and a
concrete suggested fix.

| Severity | Means |
|---|---|
| **BLOCKER** | building from this would produce the wrong thing, or something untestable |
| **MAJOR** | a developer or tester would have to guess; likely rework |
| **MINOR** | unclear but recoverable |
| **NIT** | wording, formatting |

## Step 3 — Type-specific checks

- **Story** — walk the Definition of Ready (`docs/SDLC-PHASES.md` §4) item by item: sections
  1–5 written; `AC-n` in Given/When/Then; P1 has at least `p1_min_acs`; section 4 covers empty
  data, permission denied, concurrency, upstream failure (or says why not); out of scope not
  empty; dependencies named; traces to an `FR-n` or says why not. Each unmet item is at least MAJOR.
- **BRD** — every business requirement has an id `BR-n`, an objective `BO-n` and a source `SRC-n`; it states needs, not solutions; every objective is measurable; conflicts between sources are open questions, not silently resolved. Run `sh .aidlc/hooks/trace-check.sh --plan` and treat each `no source cited` as MAJOR.
- **PRD** — every requirement has an id `FR-n` that traces to a `BR-n` (the plan check: an uncovered BR is a BLOCKER for a Must BR); requirements say *what*, not *how*; NFRs are
  measurable; out of scope exists; open questions that block a Must requirement are flagged.
- **ADR** — real options including "do nothing"; consequences include what becomes harder;
  the decision is stated in the active voice.
- **Test plan** — every `AC-n` and every edge-case row is covered by a `TC-n` row naming it;
  run `sh .aidlc/hooks/trace-check.sh --story <ID>` and include its output.
- **Threat model** — every trust boundary has STRIDE rows; findings have owners.

## Step 4 — Verdict

Decision rule, applied mechanically:
- any **BLOCKER** → `NOT_READY`
- any **MAJOR** → `READY_WITH_FIXES`
- only MINOR / NIT, or nothing → `READY`

If you found nothing, do not write "no issues". List what you looked for and were satisfied by
under "Checked and not found" — a review with no findings and no such list did not happen.

## Step 5 — Write the review

Write `review.md` next to the artifact (for a story: `<work_dir>/<ID>/review.md`; for a PRD:
`<planning_dir>/prd-review.md`; otherwise `<artifact-name>-review.md` beside it), from
`<templates_dir>/review-template.md`. If a review.md already exists, add the new review **above**
the old one with its own date — the history of verdicts is useful.

For a **story** with verdict `READY`: set its **Readiness** row to `ready`. With any other
verdict, leave it `draft`. Never set `ready` on `READY_WITH_FIXES` — the fixes come first, then
a re-review.

Do not edit the artifact itself to fix your own findings. The owner decides; you advise.

## Step 6 — Report

Verdict, counts per severity, the BLOCKERs and MAJORs in one line each, and where the review was
written.

```
Next: <owner> resolves <n> findings, then /review-artifact again - verdict <VERDICT>
Next: /test-plan <ID> - story is READY
```
