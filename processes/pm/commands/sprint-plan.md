---
description: Plan a sprint from Definition-of-Ready stories only — capacity, velocity from history, dependencies and risks — written to the sprint file for the team to confirm.
role: pm
next: standup status-report
phase: 3
argument-hint: "<sprint name> [start date] [end date]"
---

Propose a sprint the team can actually finish. The plan is the team's commitment, not the
agent's: you assemble the evidence and a proposal; the team decides in the planning meeting.

---

## Step 1 — Settings and sources

Read `aidlc.yaml`: `planning_dir`, `work_dir`, `planning_root`, `templates_dir`, `ado_org`,
`ado_project`.

**Where the backlog lives.** Azure DevOps owns work-item state. If `ado_org` is set and `az` is
installed and signed in, read the backlog from it — e.g.
`az boards query --org <ado_org> --project <ado_project> --wiql "SELECT [System.Id],[System.Title],[System.State],[Microsoft.VSTS.Scheduling.StoryPoints] FROM WorkItems WHERE [System.WorkItemType] IN ('User Story','Bug','Task') AND [System.State] NOT IN ('Closed','Done','Removed')"`.
Otherwise work from `<work_dir>/*/story.md` and say that the tracker was not consulted. Never guess
a work item's state.

## Step 2 — Capacity

Ask for, or read from the previous sprint file: who is available, how many days, leave, support
rota, known meetings. Compute available person-days.

**Velocity**: points completed in the last three sprints, from `<planning_dir>/sprints/*.md`
(the review section) or the tracker. If there is no history, say so and plan conservatively — a
first sprint is a measurement, not a target.

## Step 3 — Candidate stories: only ready ones

A story is a candidate only if it meets the Definition of Ready (`docs/SDLC-PHASES.md` §4) —
in practice: `story.md` exists, **Readiness: ready**, a review verdict of READY, and its
dependencies are done or in this sprint. For each backlog item in priority order, check and list:

| ID | Title | Points | Pri | Ready? | If not, what is missing | Depends on |
|---|---|---|---|---|---|---|

Stories that are not ready are **not** pulled in "to be refined during the sprint". List them as
the refinement agenda instead — that is useful output.

Also check: does QA have a test plan for each candidate (`test-plan.md`)? Missing plans are a
risk, not a blocker.

## Step 4 — Propose the sprint

Fill to roughly **80% of average velocity** (or of capacity-adjusted velocity), highest priority
first, respecting dependencies. Put the next few ready stories under **Stretch**. Propose a
**sprint goal** — one sentence a stakeholder would recognise as value; if the committed stories
do not share a goal, say so.

Risks: dependencies on other teams, single points of knowledge, high-risk paths needing threat
models or security reviews, stories with large unknowns.

## Step 5 — Write and confirm

Write `<planning_dir>/sprints/<sprint name>.md` from `<templates_dir>/sprint-template.md`,
sections 1–5, marked **Proposed**. Present it; the team confirms or changes it. Only when the
person says the sprint is agreed: mark it **Committed**, and — if they ask — update the tracker
iteration for each story (`az boards work-item update --iteration …`), showing the commands first.

```
Next: team confirms the plan in sprint planning - <n> points proposed against <n> average velocity
```
