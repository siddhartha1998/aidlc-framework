# <Product / feature area> — Product Requirements

| | |
|---|---|
| **Owner** | `<BA / PO name>` |
| **Status** | `draft` · `in review` · `ready` — only a `review-artifact` verdict of READY sets `ready` |
| **Version** | `<n>` — changes are listed in section 11 |
| **Date** | `<YYYY-MM-DD>` |
| **Review** | `<planning_dir>/prd-review.md` — verdict must be READY before stories are written from it |
| **BRD** | `<planning_dir>/brd.md` — every FR traces to a BR there |
| **Sources** | `<planning_dir>/sources/index.md` — every requirement cites one (`SRC-n`) |

---

## 1. Problem statement

*What is true today, for whom, and what it costs them. No solution in this section.*

## 2. Goals and non-goals

**Goals** — measurable where possible:
- G-1: <outcome>, measured by <metric>, target <value> by <date>

**Non-goals** — what this deliberately does not try to achieve:
- <…>

## 3. Personas

| Persona | Who they are | What they need from this | What they must never be able to do |
|---|---|---|---|
| | | | |

## 4. User journeys

*The main paths end-to-end, in plain steps. One journey per heading.*

### J-1: <name>
1. <step>

## 5. Functional requirements

*What the product shall do, each traced to the business requirement it serves. Stories trace to
these `FR-n` ids, so they are permanent: never renumber — retire one with ~~strike-through~~ and
add a new id. Each says WHAT, not HOW. One testable statement per row.*

| Id | Requirement | Traces to | Priority | Source |
|---|---|---|---|---|
| FR-1 | The system shall … | BR-1 | Must / Should / Could / Won't | SRC-n (section) · or a named person + date |

> Every `BR-n` in the BRD needs at least one `FR-n` here. Check: `sh .aidlc/hooks/trace-check.sh --plan`

## 6. Business rules

*Rules that hold regardless of screen or API: limits, approvals, calculations, state changes.*

| ID | Rule | Example |
|---|---|---|
| RULE-1 | | |

## 7. Non-functional requirements

*Same columns as section 5. Name the area (performance, security and compliance — PCI DSS, PII,
data residency — availability, audit, accessibility) and how it will be verified.*

| Id | Requirement (area: how verified) | Traces to | Priority | Source |
|---|---|---|---|---|
| NFR-1 | Performance: … — verified by … | BR-n or — | Must | SRC-n |
| NFR-2 | Security / compliance: … — verified by … | | | |

## 8. Out of scope

- <what a reasonable stakeholder might assume is included, and is not>

## 9. Assumptions, dependencies and risks

| Type | Description | Owner | Mitigation / trigger to revisit |
|---|---|---|---|
| Assumption | | | |
| Dependency | | | |
| Risk | | | |

## 10. Open questions

| # | Question | Who answers | Needed by | Answer |
|---|---|---|---|---|
| Q-1 | | | | |

> A question that blocks a Must requirement blocks every story built from it. Say so here.

## 11. Change log

| Version | Date | What changed | Why |
|---|---|---|---|
| 1 | | first draft | |
