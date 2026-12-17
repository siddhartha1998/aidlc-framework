---
description: Close the sprint — committed vs completed, velocity, carry-over, Definition-of-Done escapes, quality and AI-usage metrics — and run a retrospective with owned actions.
role: pm
next: sprint-plan status-report
phase: 8
argument-hint: "<sprint name>"
---

Close the sprint with numbers the team can trust and a retrospective that changes something. The
AI-usage metrics exist to answer one question honestly: is the AI-assisted flow making delivery
better, or just faster at producing rework?

Metrics describe the system, not people. Never break them down by person.

---

## Step 1 — Sources

Read `aidlc.yaml` (`planning_dir`, `work_dir`, `planning_root`, `ado_org`, `ado_project`) and the
sprint file `<planning_dir>/sprints/<sprint>.md` (committed and stretch stories). Gather, for the
sprint's dates:

- each committed story's state: tracker state if available; else Implementation record, PR, and
  QA sign-off in `test-plan.md`;
- merged PRs and how many review rounds each needed (platform CLI if available);
- bugs raised during the sprint, and any against stories closed in earlier sprints (escapes);
- `.git/aidlc-audit.log` in each repository (the guardrails' log of denials and would-deny events,
  per clone — ask team members to share theirs if useful).

Say which sources were unavailable.

## Step 2 — Delivery

| | Committed | Completed | Carried over |
|---|---|---|---|

"Completed" means the Definition of Done is met — merged **and** QA PASS / PASS_WITH_RISKS. Merged
without sign-off is not completed; count it separately as a **DoD escape** and name the missing
items. For each carried-over story: why, in a few words.

Velocity: completed points, and the three-sprint average including this one.

## Step 3 — Quality

- Bugs found in sprint vs. escaped (found after a story was closed, or in production).
- PRs needing more than one review round, and the common reasons if visible.
- Trace-check gaps at sign-off; PASS_WITH_RISKS sign-offs and their accepted risks.

## Step 4 — AI-assisted delivery

- Stories that went through the gated flow (story with criteria before code → explain-change →
  developer review recorded → story-complete → PR): count of n.
- Guardrail events from the audit logs: denials and would-deny counts by reason — high counts of
  one reason usually mean a confusing rule or a missing story, not misbehaviour.
- Rework signals: stories reopened, PRs reverted, "not verified" items that later failed.

Present these as observations with the evidence, not judgements.

## Step 5 — Retrospective

Ask the team (or use what they give you): what to **keep**, **drop**, **try**. Every *try* gets an
owner and a date, or it is a wish. Suggest at most three tries, drawn from the evidence above. If
something learned should outlive the sprint, propose a `/remember` entry.

## Step 6 — Write

Fill section 6 of the sprint file from the template. Do not change sections 1–5 — they record
what was planned, and the difference is the point.

```
Next: /sprint-plan <next sprint> - velocity now <n>, <n> stories carried over
```
