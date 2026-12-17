---
description: Push stories from the backlog files to the team's board (Azure Boards, GitHub Issues or GitLab Issues) as work items linked to their requirement IDs, write the work-item id back into each story, and report where the board and the files disagree.
role: ba
next: refine-backlog status-report
phase: 3
argument-hint: "[story id ... | ready | epic <id> | check]"
---

Keep the board and the story files in step. The files are the source of truth for *what* a story
says (the ask, the acceptance criteria, the `FR-n` it serves). The board is where the team tracks
*who and when*. This command creates the missing work items, links them to their epic and
requirement, and records each work-item id in its story. It never deletes or closes anything.

---

## Step 1 — Settings and connection

Read `aidlc.yaml`: `tracker` (`azure` | `github` | `gitlab`), `connect` (`cli` | `mcp` | `both`),
`ado_org`, `ado_project`, `work_dir`, `planning_dir`, `id_regex`.

Choose how to reach the board, under **the person's own sign-in**:
- `connect: mcp` or `both`, and this session has the tracker's MCP tools (server `azure-devops`,
  `github` or `gitlab`): use those tools.
- Otherwise the CLI: `az boards` (Azure, with the `azure-devops` extension), `gh` (GitHub) or
  `glab` (GitLab).

Check you are signed in before planning anything: a cheap read such as `az boards query --wiql
"SELECT [System.Id] FROM workitems WHERE [System.Id] = 1"`, `gh auth status`, `glab auth status`,
or one MCP read (list projects / get the current user). If it fails, **stop** and tell the
person to run `aidlc connect` (it signs them in with their own account). Never ask for, paste or
store a token.

`tracker: none` or empty: say the project has no board configured (set `tracker:` in
`aidlc.yaml`) and stop.

## Step 2 — Collect the stories

The argument picks the stories:
- story ids → those stories
- `ready` (the default) → every story whose **Readiness** is `ready`
- `epic <id>` → that epic's stories
- `check` → no changes at all: only Step 3's comparison

From each `<work_dir>/<ID>/story.md` read: ID, title, **Epic**, **Requirement** (`FR-n`, and the
`BR-n` it traces to in `<planning_dir>/prd.md`), **Points**, **Priority**, **Tracker item**,
**Readiness**, the ask (section 1) and the acceptance criteria (`AC-n`, Given/When/Then).

## Step 3 — Compare with the board

For every story that already has a **Tracker item**, read that item. List each disagreement:
- the title differs from the story's
- the story is `ready` but the item is still in its first state (New / To Do / open), or the
  reverse: the item is active or done while the story is still `draft`
- the item is closed, but the story has no *Done* record
- the item does not exist, or belongs to another project

Stories with no **Tracker item** are candidates to create. With `check`, report this and stop.

## Step 4 — Plan, then ask

Show one table: story, action (**create** / **update title and criteria** / **link to epic** /
**leave**), and for creates the work-item type, title, tags and parent. Below it, show the exact
commands or MCP calls you will make. **Run nothing until the person says yes.** They may drop
rows. Updates touch only title, description, acceptance criteria and tags. Never change state,
assignee or iteration unless the person asks for that item by name.

## Step 5 — Create and link

Title: `<ID> <story title>` when the story ID is not the tracker's own id; otherwise the title
alone. Body: the ask, the acceptance criteria, `Requirement: FR-n (BR-n)`, and the story file's
repository path. Tags or labels: `story`, the `FR-n` and the `BR-n`.

**Azure Boards.** MCP: the work-item create tool (`wit_create_work_item`), then the link tool for the
parent epic. CLI:

```sh
az boards work-item create --org <ado_org> --project "<ado_project>" --type "User Story" \
  --title "<title>" --description "<ask, as HTML>" \
  --fields "Microsoft.VSTS.Common.AcceptanceCriteria=<AC-n list, as HTML>" \
           "Microsoft.VSTS.Scheduling.StoryPoints=<points>" "System.Tags=story; FR-3; BR-2"
az boards work-item relation add --org <ado_org> --id <new id> --relation-type parent --target-id <epic id>
```

The work-item type depends on the project's process: **User Story** (Agile), **Product Backlog
Item** (Scrum), **Issue** (Basic). If the create fails on the type, ask which one this project
uses. Priority maps P1→1, P2→2, P3→3.

**GitHub Issues.** MCP: the issue create tool (`create_issue`). CLI:

```sh
gh issue create --title "<title>" --label story --body "<ask>

## Acceptance criteria
- [ ] AC-1 ...

Requirement: FR-3 (BR-2) · Story file: <work_dir>/<ID>/story.md"
```

If the `story` label does not exist, ask before creating it (`gh label create story`). Link the
epic as a parent issue (sub-issue) only if the project already uses sub-issues.

**GitLab Issues.** MCP: the issue create tool. CLI:
`glab issue create --title "<title>" --label story --description "<same body>"`.

## Step 6 — Write back

For each item created, set the story's **Tracker item** row to the id and its URL, for example
`AB#1234 (https://dev.azure.com/org/project/_workitems/edit/1234)` or `#57`. Change nothing else
in the story. If the team uses tracker ids as story IDs, do not rename the story folder: tell the
person the new id and let them decide.

## Step 7 — Report

The final table: story → work item (id, link), what was created or updated, and every
disagreement from Step 3 that is still open. Then the checks:

```sh
sh .aidlc/hooks/trace-check.sh --plan
```

Every `Must FR-n has no story yet` line is a requirement with nothing on the board. The person
signs off the sync; the board's state from now on belongs to the team.
