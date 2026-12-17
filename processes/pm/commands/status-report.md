---
description: Write a stakeholder status report — RAG per epic with the reason, milestones, risks and issues, and the decisions needed from stakeholders — from tracker and repository evidence.
role: pm
next: standup
phase: 8
argument-hint: "[audience] [period]"
---

Tell stakeholders where things stand, in their language, with the bad news first. A status report
that is green until the week before the deadline was never a status report.

---

## Step 1 — Audience and period

Ask who it is for (sponsor, client, steering group, partner) and the period. The audience decides
the detail: a sponsor needs outcomes, dates, risks and decisions; nobody outside the team needs
story ids or file names.

## Step 2 — Gather

Read `aidlc.yaml` (`planning_dir`, `work_dir`, `planning_root`, `release_dir`, `ado_org`,
`ado_project`). Sources:
- the PRD goals and milestones (`<planning_dir>/prd.md`), the epics and their stories;
- sprint files in `<planning_dir>/sprints/` — committed vs. completed, velocity;
- tracker state (if `ado_org` is set) — completed vs. remaining points per epic;
- releases in `<release_dir>` — shipped and planned;
- open Critical / High bugs; incidents in the period (`incident_dir`);
- open questions in the PRD and threat-model findings without owners.

## Step 3 — RAG per epic, with the reason

| Epic / milestone | Status | Why (one line, evidence) | Forecast vs. target date |
|---|---|---|---|

- **Green** — on track on the evidence (remaining work ÷ velocity fits before the date).
- **Amber** — at risk; a named action could recover it.
- **Red** — will miss without a decision from someone outside the team.

Forecast from velocity and remaining points, and show the arithmetic briefly. Do not report green
because nothing has visibly gone wrong — "no data" is amber.

## Step 4 — Risks, issues, decisions

- **Risks** (might happen): impact, likelihood, mitigation, owner.
- **Issues** (happening now): impact, action, owner.
- **Decisions needed** — the most important section: what, from whom, by when, and what happens
  if it is not made by then.

## Step 5 — Write

One page. Order: summary (three lines), decisions needed, RAG table, risks and issues, delivered
this period, next period. Write it to `<planning_dir>/status/<YYYY-MM-DD>.md` and show it. Do not
send it anywhere — the person sends it.

```
Next: <person> sends the report - <n> decisions needed from <whom>
```
