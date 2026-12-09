---
description: Tell me what to run next — by role and intent, or by where a story stands against the Definition of Ready and Done.
role: all
phase: 0-8
argument-hint: "[role and what you want to do] | [work-item id]"
---

Answer "what do I do next?" for whoever is asking, from the framework's process contract — not
from general knowledge of how teams usually work. This project's rules are in `aidlc.yaml` and
the framework's `docs/SDLC-PHASES.md`; if the two seem to disagree, `aidlc.yaml` wins for paths
and settings, SDLC-PHASES for process.

---

## Step 1 — Read the project's settings

Read `aidlc.yaml` at the repository root (or the nearest parent that has one). Note
`work_dir`, `templates_dir`, `planning_dir`, `adr_dir`, `memory_file`, `gate_mode`,
`trace_mode` and which guardrails are on (`guard_*`). If there is no `aidlc.yaml`, say the
framework is not set up here and the first step is `aidlc init <repo>`; stop.

## Step 2 — Decide which question is being asked

The argument (or the person's message) is one of three things:

1. **A work-item id** (it matches `id_regex`) → go to step 4.
2. **A role and an intent** ("I'm QA and the sprint starts tomorrow") → go to step 3.
3. **Nothing** → if the prompt context names the person's role ("Your role on this PC: ..."),
   use it and ask only the second question. Otherwise ask two questions, and only these two:
   - Which role are you working as today? (BA / Product Owner, Architect, Tech Lead, Developer,
     QA, PM / Scrum Master, Release / Ops)
   - What are you about to do, or what just happened?

## Step 3 — Role and intent → the next command

Answer from this table. Name **one** next command and why, then at most two that usually follow.

| Role | Situation | Run |
|---|---|---|
| Tech Lead | adopting the framework in a repo | `aidlc init <repo>`, then `aidlc doctor <repo>` |
| Tech Lead / BA | existing codebase, no written requirements | `/requirements-from-code` |
| BA | new initiative, product or feature area | `/import-sources` (attachments), `/write-brd`, `/review-artifact`, `/write-prd`, `/review-artifact` |
| BA | an approved PRD, no stories yet | `/refine-backlog` |
| BA | one story to write | `/write-story` |
| BA | ready stories, not yet on the board | `/sync-board` (creates the work items, linked to their `FR-n`) |
| anyone | first time on this PC, or "not signed in" | `aidlc connect` (your own account for git and the tracker) |
| anyone | a document needs a second opinion | `/review-artifact <path>` |
| Architect | a story or epic needs a technical design | `/write-design <ID>` → `/review-design` |
| Architect | choosing a framework, library, database or service | `/tech-stack-decision` |
| Architect / Tech Lead | a decision that is hard to reverse | `/write-adr` |
| Architect / Tech Lead | scope touches `high_risk_paths`, payments, auth, PII | `/threat-model` |
| Architect | a PR drifts from the design, or touches `high_risk_paths` | `/review-design <PR>` |
| Developer | the pipeline is red | `/fix-build` |
| PM / Tech Lead | how are we doing? numbers for a retro or status report | `aidlc metrics --board` |
| QA | stories are ready, sprint is coming | `/test-plan <ID>` for each |
| PM | sprint planning | `/sprint-plan` |
| PM | daily | `/standup` |
| Developer | picking up a story | `/start-work <ID>` → `/implement` |
| Developer | fixing a bug | `/start-work <BUG-ID>` → `/debug` |
| Developer | code written | `/explain-change` → your own review → `/document-change` → `/story-complete` → `/create-pr` |
| QA | build available for testing | `/automate-tests <ID>`, `/trace-check <ID>`, then `/qa-signoff <ID>` |
| QA / anyone | something is broken | `/raise-bug` |
| Ops | preparing a release | `/release-plan <version>` → `/go-live-check <version>` |
| Ops | production incident | `/incident` |
| PM | end of sprint | `/sprint-review` |
| anyone | learned something the hard way | `/remember` |

If the situation is not in the table, find the phase in `docs/SDLC-PHASES.md` section 2 and
answer from its row. If it is genuinely outside the process, say so rather than forcing a fit.

## Step 4 — A work-item id → where it stands

Read `<work_dir>/<ID>/` (story.md or bug.md or research.md, test-plan.md, review.md). Report:

**Phase**: which phase of SDLC-PHASES it is in, judged from the evidence, not from the tracker.

**Definition of Ready** — each item met / not met / unknown, with the evidence:
1. story sections 1–5 written (not template text)
2. `AC-n` criteria in Given/When/Then; P1 has at least `p1_min_acs`
3. edge cases cover empty data, permission denied, concurrency, upstream failure
4. out of scope not empty
5. dependencies and open decisions named
6. review verdict READY (or READY_WITH_FIXES with fixes resolved) — from review.md; with
   `ready_gate: on`, the story's Readiness row must say `ready` before the agent may code
7. traces to an `FR-n` (PRD) or says why not
8. QA has read the criteria — test-plan.md exists

**Definition of Done** — only if implementation has started:
1. AC status in the Implementation record
2. trace check: run `sh .aidlc/hooks/trace-check.sh --story <ID>` and report the result
3. feature document updated (`sh .aidlc/hooks/doc-check.sh` on the branch, if it is checked out)
4. Developer review field filled — by a person
5. PR open / merged
6. QA sign-off verdict from test-plan.md section 5

Do not mark an item met because it is probably met. "Unknown — <what would tell us>" is a
correct answer.

## Step 5 — Answer

Keep it short: the status (if an id was given), then the single next action and who does it.

```
Next: <command> - <who runs it, and why this one>
```
