# <Initiative name> — Business Requirements (BRD)

| | |
|---|---|
| **Sponsor** | `<business owner who funds and accepts this>` |
| **Author** | `<BA name>` (drafted with the write-brd workflow) |
| **Status** | `draft` · `in review` · `ready` — only a `review-artifact` verdict of READY sets `ready` |
| **Version** | `<n>` — changes in section 11 |
| **Date** | `<YYYY-MM-DD>` |
| **Sources** | `<planning_dir>/sources/index.md` — every requirement below cites one (`SRC-n`) |

> The BRD says **why** the business needs this and **what** must be true for the business to
> accept it. The PRD turns each `BR-n` into product requirements (`FR-n`), stories trace to those,
> tests trace to the stories: `BR → FR → story AC → test case → test code`.
> Never renumber an id. Retire one with ~~strike-through~~ and add a new id.

---

## 1. Executive summary

*4–6 sentences a new stakeholder can read in a minute: the business problem, the outcome
expected, and the recommended path. No technical terms.*

## 2. Business problem and opportunity

*What is true today, who is affected, how often, what it costs (money, time, risk,
reputation), and why now. No solution in this section.*

## 3. Business objectives

| Id | Objective | Success measure (metric, source, threshold) | Target date | Priority |
|---|---|---|---|---|
| BO-1 | | | | Critical / High / Medium |

## 4. Stakeholders

| Stakeholder / group | Interest | Influence | R / A / C / I for sign-off |
|---|---|---|---|
| | | High / Med / Low | |

## 5. Business requirements

*What the business needs — not how the system does it. One testable need per row.*

| Id | Requirement | Objective | Priority | Source |
|---|---|---|---|---|
| BR-1 | The business needs … | BO-1 | Must / Should / Could / Won't | SRC-n (section) · or a named person + date |

## 6. Business rules

*Rules that hold regardless of system: limits, approvals, calculations, regulations.*

| Id | Rule | Example | Source |
|---|---|---|---|
| RULE-1 | | | SRC-n |

## 7. Scope

**In scope** (`SC-n`)
- SC-1: <capability, user group, data, integration>

**Out of scope** (`OOS-n`) — with the reason, so nobody re-asks
- OOS-1: <what a reasonable stakeholder would assume is included> — <why deferred>

## 8. Assumptions and constraints

| Id | Type | Statement | Impact if wrong / limit it imposes | Source |
|---|---|---|---|---|
| A-1 | Assumption | | | |
| C-1 | Constraint (budget · timeline · regulation · technology · organisation) | | | |

## 9. Business risks

| Id | Risk | Probability | Impact | Mitigation | Escalation trigger |
|---|---|---|---|---|---|
| RISK-1 | | H / M / L | H / M / L | | |

## 10. Open questions

| Id | Question | Blocks | Who answers | Needed by | Answer |
|---|---|---|---|---|---|
| Q-1 | | BR-n | | | |

> A question that blocks a Must requirement blocks the PRD rows built from it. Say so here.

## 11. Sign-off and change log

| Version | Date | What changed | Why | Approved by |
|---|---|---|---|---|
| 1 | | first draft | | |
