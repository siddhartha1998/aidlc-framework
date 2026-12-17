---
description: Break an epic or PRD area into INVEST stories, estimate them, check each against the Definition of Ready, and optionally create them in the tracker after confirmation.
role: ba
next: write-story sync-board sprint-plan
phase: 3
argument-hint: "<epic id | BR range | planning doc>"
---

Turn a requirement area into a backlog a team can pull from: small, independent stories, each
traced to a requirement, each honest about whether it is ready. This is grooming, not writing
every story in full — `/write-story` does that for the ones going into the next sprint.

---

## Step 1 — Settings and inputs

Read `aidlc.yaml`: `work_dir`, `templates_dir`, `planning_dir`, `id_regex`, `p1_min_acs`,
`ado_org`, `ado_project`. Read the source: the epic, the PRD section (`FR-n` range), or the
document named. List the existing story folders in `<work_dir>` so you do not duplicate one.

If `tracker` is set and you can reach it (its MCP tools when `connect` is `mcp`/`both`, else
`az boards query` / `az boards work-item show`, `gh issue list`, `glab issue list`), read the epic
and its existing children from the board. Otherwise work from the files. Do not guess what is in
the tracker.

## Step 2 — Slice the work

Propose stories that are **INVEST**: Independent, Negotiable, Valuable, Estimable, Small,
Testable. Slice by user-visible behaviour, not by layer — "refund a paid order" is a story;
"refund database table" is not.

Useful splits when a story is too big: by workflow step, by business rule, by data variation,
by happy path vs. error paths, by role, by operation (create / read / update / delete),
"simple version first".

An **epic** gets no code of its own — its criteria live in its children. If someone wants to
start coding the epic, the answer is this command.

For each proposed story give: proposed title, the `FR-n` it serves (and, through it, the `BR-n`), one-line ask, rough
acceptance criteria (headlines only), dependencies, and an estimate in points (1, 2, 3, 5, 8).
Anything over 8 is split again. Estimates are proposals for the team — say so.

## Step 3 — Readiness check, honestly

For each story, against the Definition of Ready in `docs/SDLC-PHASES.md` §4:

| Story | Has story.md | ACs | Edge cases | Out of scope | Deps clear | Reviewed | Ready? |
|---|---|---|---|---|---|---|---|

Most new stories will be `no` in several columns. That is fine and useful: it is the work list.

## Step 4 — Agree, then write

Present the slicing as a table and **ask the person to confirm, change or reject it** before
writing anything. When agreed:

- For each story, create `<work_dir>/<ID>/story.md` from the template, with the ask, the
  requirement link and the headline criteria filled in as `draft`. Do not invent the details the
  headlines leave out — leave them for `/write-story` with the person.
- Ids: use tracker ids if the project uses them (ask for each, or create the items — next bullet);
  otherwise the project's typed ids.
- **Tracker**: only if `tracker` is set and the person says yes, run the `sync-board` workflow
  for these stories. It creates the work items (through the tracker's MCP tools or the CLI,
  under the person's own sign-in), links them to the epic and requirement, and records each id
  in the story's **Tracker item** row.

## Step 5 — Report

The backlog table (id, title, points, FR, readiness), total points, and the stories closest to
ready. Then prove the backlog covers the PRD:

```sh
sh .aidlc/hooks/trace-check.sh --plan
```

Report every `Must FR-n has no story yet` line — each is a requirement nobody will build unless a
story is added — and any story naming an `FR-n` that is not in the PRD.

```
Next: /write-story <ID> for the stories planned for the next sprint
```
