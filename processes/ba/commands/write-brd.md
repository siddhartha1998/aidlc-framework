---
description: Generate the Business Requirements Document from the BA's brief and attached files - objectives, stakeholders, scope, BR-n business requirements with sources, rules, risks and open questions.
role: ba
next: review-artifact write-prd
phase: 1
argument-hint: "[brief, or files to read]"
---

Draft the BRD: **why** the business needs this initiative and **what** must be true for the
business to accept it. It is the top of the traceability chain:
`BR-n (BRD) → FR-n (PRD) → story AC-n → test case TC-n → test code`.

**Generate first, then ask.** Do not open with a questionnaire. Read everything the BA gave you,
draft every section you can, cite where each statement came from, and turn every gap into an
open question. Then ask only the questions that block a Must requirement. A BA reviewing a
draft is faster than a BA answering twenty questions.

**You are a scribe, not the sponsor.** Every requirement must come from a source: a registered
document (`SRC-n`) or a named person. A plausible invented requirement is worse than a missing
one, because it looks settled. Where nobody has said it, it is an open question.

---

## Step 1 — Settings and existing BRD

Read `aidlc.yaml`: `planning_dir` (default `docs/planning`) and `templates_dir`. If
`<planning_dir>/brd.md` exists, this is an **update**: read it, keep every id, continue numbering
from the highest, add a change-log row, never renumber or reuse an id.

## Step 2 — Register the input

Whatever the BA provided — a typed brief, attached files, a folder — register it first so every
requirement can cite it:

```sh
sh .aidlc/hooks/extract-text.sh --brief "<the brief, verbatim>" <files...>
```

(This is the `import-sources` workflow; follow it if there is more than a couple of files or
anything could not be extracted.) Then read `<planning_dir>/sources/index.md` and every source
file you will draw from.

## Step 3 — Extract, section by section

Work through `<templates_dir>/brd-template.md` in order. For each section, take what the sources
say and record **where**:

| Section | Look in the sources for | Write it as |
|---|---|---|
| 2 Problem | pain, cost, frequency, why now | prose, no solution |
| 3 Objectives | targets, KPIs, dates, "we want to…" | `BO-n` with a measurable success measure |
| 4 Stakeholders | names, teams, approvers, regulators | table with influence and sign-off role |
| 5 Business requirements | needs, "must", "shall", obligations, contract clauses | `BR-n`: "The business needs …", one testable need per row, `Objective` = the `BO-n` it serves, `Source` = `SRC-n (section)` |
| 6 Rules | limits, approvals, fees, calculations, regulations | `RULE-n` with an example |
| 7 Scope | included / excluded capabilities, phases | `SC-n`, `OOS-n` with reasons |
| 8 Assumptions / constraints | budget, deadlines, technology, regulation | `A-n` with impact if wrong, `C-n` |
| 9 Risks | business risks (market, regulatory, adoption, cost) | `RISK-n` with probability, impact, mitigation, trigger |
| 10 Open questions | conflicts between sources, unmeasurable words, missing owners | `Q-n` with what it blocks and who answers |

Rules while extracting:
- **Quote, then rephrase.** If a source says it, cite it. If two sources disagree, write the
  requirement from neither — raise a `Q-n` naming both.
- **A solution is not a requirement.** "Use Azure Service Bus" → ask what need it serves; the
  need is the `BR-n`, the technology belongs to an ADR.
- **No unmeasurable words.** "Fast", "secure", "user-friendly" become a `Q-n` asking for the
  number or the check.
- **One need per row.** Split compound rows.
- **Priorities come from the sources or the sponsor.** If none was given, write `Should` and
  raise a `Q-n` — do not mark something `Must` on your own judgement.
- **iMark context:** payment, card and personal data imply PCI DSS, PII and NRB/regulator
  obligations — when the sources touch them, add the matching rule or a `Q-n`; never assume
  they do not apply.

## Step 4 — Write the draft

Write `<planning_dir>/brd.md` from the template. Fill the header (sponsor, author, date,
`Status: draft`). Ids: `BO-n`, `BR-n`, `RULE-n`, `SC-n`, `OOS-n`, `A-n`, `C-n`, `RISK-n`, `Q-n`.
Keep the template's table columns exactly — the plan check reads them.

## Step 5 — Check it mechanically

```sh
sh .aidlc/hooks/trace-check.sh --plan
```

Fix every `no source cited` it reports: find the source, or turn the row into an open question.
(Coverage gaps — BRs without FRs — are expected until the PRD exists.)

## Step 6 — Ask only what blocks

Show the person:
- the objectives and the count of `BR-n` by priority;
- every open question that blocks a **Must** requirement — ask these now, in one short list;
- every conflict between sources you found.

Fold their answers in, citing them as `<name>, <date>` (or register a typed answer as a source
with `extract-text.sh --brief`), and update the change log. Ask them to read the whole document:
a BRD the sponsor has not read is a BRD you wrote for yourself.

## Step 7 — Hand over

```
Next: review-artifact <planning_dir>/brd.md - then write-prd from the BRD once it is READY
```
