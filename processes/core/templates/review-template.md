---
artifact: <path of the reviewed artifact>
artifact_type: prd | story | adr | design | test-plan | threat-model | other
date: <YYYY-MM-DD>
verdict: READY | READY_WITH_FIXES | NOT_READY
blocker: 0
major: 0
minor: 0
nit: 0
reviewed_by: <agent-assisted panel; confirmed by NAME>
---

# Review — <artifact title>

## Verdict: <READY / READY_WITH_FIXES / NOT_READY>

*One paragraph: why this verdict. Decision rule: any BLOCKER → NOT_READY; any MAJOR →
READY_WITH_FIXES at best; only MINOR / NIT → READY.*

## Findings

| # | Severity | Lens | Where (section / line) | Finding | Suggested fix |
|---|---|---|---|---|---|
| F-1 | BLOCKER / MAJOR / MINOR / NIT | Skeptic / Builder / Breaker / Tester | | | |

**Lenses:**
- **Skeptic** — is this the right thing? Unstated assumptions, missing "why", scope creep.
- **Builder** — can a developer build exactly this without guessing? Ambiguity, missing data, contradictions.
- **Breaker** — how does it fail? Edge cases, permissions, concurrency, abuse, upstream failure.
- **Tester** — can each claim be proved by someone who did not write it? Observable, testable, traceable.

## Checked and not found

*What the panel looked for and was satisfied by. "No findings" without this list is not a review.*

## Panel dissent

*Where two lenses disagreed, and how it was settled — or that it was left to the owner.*

## Definition of Ready (stories only)

| # | Item | Met? |
|---|---|---|
| 1 | story.md sections 1–5 written, not template text | |
| 2 | ≥1 `AC-n` in Given/When/Then; P1 has ≥ `p1_min_acs` | |
| 3 | Section 4 covers empty data, permission denied, concurrency, upstream failure | |
| 4 | Out of scope not empty | |
| 5 | Dependencies and open decisions named; none blocks the sprint | |
| 6 | This review READY (or READY_WITH_FIXES, all fixes resolved) | |
| 7 | Traces to an `FR-n`, or says why not | |
| 8 | QA has read the criteria and can test each one | |

## Resolution log

| Finding | Resolution | By | Date |
|---|---|---|---|
| F-1 | | | |
