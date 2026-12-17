---
description: Prepare the daily standup from evidence — commits, open PRs and story records since the last working day — per person and story, flagging blockers, stale PRs and stories stuck in progress.
role: pm
next: status-report sprint-review
phase: 4-5
argument-hint: "[since date] [stale-days, default 3]"
---

Prepare a standup summary from what actually happened, so the meeting can spend its fifteen
minutes on blockers rather than recitation. Evidence beats memory: commits, PRs and story records
say what moved; the meeting says why things did not.

This is a summary for the team, not a performance report on individuals. Do not rank people,
count their commits as productivity, or comment on who did "less".

---

## Step 1 — Window and sources

The window is since the last working day (Friday on a Monday) unless a date is given. Read
`aidlc.yaml` (`planning_dir`, `work_dir`, `planning_root`, `ado_org`, `ado_project`) and the
current sprint file in `<planning_dir>/sprints/` for the committed stories.

Gather:

```sh
git fetch --all --prune
git log --all --since="<window start>" --pretty=format:"%h|%an|%ad|%s" --date=short
```

- branches per story id (branch names carry the id);
- open PRs and their age and review state — `az repos pr list` (Azure DevOps), `gh pr list`
  (GitHub) or `glab mr list` (GitLab), whichever the remote uses and is signed in;
- each committed story's Implementation record and test-plan sign-off;
- tracker state if `ado_org` is set.

If a source is unavailable, say which and carry on with the rest.

## Step 2 — Per story

For each story in the sprint:

| Story | Who | Moved since last standup | Next (from the record / PR) | Blocked? |
|---|---|---|---|---|

"Moved" is evidence: commits, a PR opened or updated, a review given, a test plan written, a
sign-off. No evidence is "no visible movement" — say it neutrally; there may be good reasons.

## Step 3 — Flags

- **Blocked** — stories whose record or PR says blocked, or that depend on an unfinished story.
- **Stale PRs** — open longer than the stale threshold (default 3 days) or waiting on review.
- **Stuck** — in progress more than the threshold with no movement.
- **Process smells** — a PR with an empty Developer review field, a merged story without QA
  sign-off, a story in progress whose `story.md` is still `draft`.
- **Sprint burn** — points done vs. elapsed days; say plainly if the goal is at risk.

## Step 4 — Output

A short summary the team can read in two minutes: flags first, then the per-story table. No
padding. If nothing is blocked, say so in one line.

```
Next: standup - <n> blockers, <n> stale PRs to discuss
```
