---
description: Start a work item — establish its type and id, create the correctly named branch from the remote default, and make sure its description exists before any code is written.
role: dev
next: plan-change implement debug
phase: 4
argument-hint: "<work-item id> [title]"
---

Start a work item: pick the issue type, create the branch, and make sure the description
exists before any code is written.

Run this instead of creating the branch by hand. The branch prefix is not cosmetic — every
guardrail reads it to decide which rules apply, so a branch named by guesswork gets the wrong
rules.

---

## Step 1 — Settings, type and id

Read `aidlc.yaml`: `work_dir`, `templates_dir`, `planning_root`, `id_regex`, `default_branch`,
`branch_prefixes` and `branch_require_id`.
Then establish three things from what the person told you, or by asking: **type**,
**work-item id**, **title**. The id must match `id_regex`. If they have no id yet, say so — the
branch can still be created, but the guardrails will have nothing to resolve and will refuse
generated code.

| Type | Prefix | Needs before code | Owes afterwards |
|---|---|---|---|
| Epic | `epic/` | — **no code at all** | — |
| Story | `feature/` | `story.md` + acceptance criteria | feature doc change-log |
| Task | `task/` | `story.md` + acceptance criteria | feature doc change-log |
| Sub-Task | `subtask/` | `story.md` + acceptance criteria | feature doc change-log |
| Bug | `bugfix/` (`fix/`, `hotfix/` when urgent) | `bug.md` with the observed behaviour | **RCA** + feature doc |
| Research / spike | `spike/` | `research.md` with the question | findings |
| Improvement / Refactor | `refactor/` `docs/` `test/` `chore/` | nothing | existing feature doc updated |

If the type is **Epic**, stop here. Do not create a working branch. An epic is a container whose
acceptance criteria live in its children; offer `/refine-backlog` to break it down, then start
one of the children.

## Step 2 — Build the branch name

```
<prefix>/<ID>-<slug>
```

The prefix must be one of `branch_prefixes` in `aidlc.yaml` (when it is set), and the id comes
right after it (an improvement such as `refactor/` or `docs/` may leave it out; so may every
branch when `branch_require_id: no`). The slug comes from the title: lower-cased,
non-alphanumerics collapsed to single hyphens, trimmed to roughly 40 characters, no trailing
hyphen. Keep the words that distinguish this work from its siblings —
`bugfix/4471-safari-login-loop`, not `bugfix/4471-fix-the-bug-where-login-loops-on-safari`.

A name that breaks the project's branch standard is refused when you create the branch, at
every commit (pre-commit) and in CI, so build it right here.

Show the branch name and let the person correct it before you run anything. A branch name is
awkward to change after the first push.

## Step 3 — Create it

Check for uncommitted work first — switching branches with a dirty tree carries the changes
onto the new branch, which is rarely what anyone wants:

```sh
git status --short
```

If the tree is dirty, say so and ask whether to stash, commit, or start from here. Then find the
base: `default_branch` from `aidlc.yaml`, or detect it:

```sh
git fetch origin
git symbolic-ref --short refs/remotes/origin/HEAD     # e.g. origin/main
git checkout -b <branch> origin/<default-branch>
```

Branch from the remote default, not from whatever happens to be checked out — otherwise an
unrelated half-finished branch becomes this work's history. If the default cannot be detected,
ask.

## Step 4 — Make sure the description exists

Stories live under the planning root: `<planning_root>/<work_dir>/<ID>/`.

- Story / Task / Sub-Task → `story.md`
- Bug → `bug.md`
- Research → `research.md`
- Improvement → nothing is needed; skip to step 5

**If it exists**, read it and summarise the contract back in three or four lines: what is being
built and the acceptance criteria by id (for a bug, the observed behaviour; for research, the
question). Worth doing even when they wrote it themselves — a criterion that cannot be summarised
usually cannot be built either. If its **Readiness** is still `draft`, say so: it has not passed
review, and building on it is a risk the person should choose knowingly.

**If it does not exist**, offer to draft it now with `/write-story` (or `/raise-bug`, or from
`<templates_dir>/research-template.md`). Ask the questions you need rather than inventing
answers. Then **ask them to read it before you write any code**.

Do not fill a template with plausible placeholders to get past the gate. The gate rejects an
unedited copy, but that is not the reason: an invented criterion is worse than a missing one,
because it looks settled.

## Step 5 — Confirm and hand back

State: the branch created, the issue type and what it requires, the description path, and the
criteria you will build against.

```
Next: /plan-change - branch and description are ready; plan before code
Next: /debug - branch and bug description are ready
Next: read the draft description - nothing is built until you have
```
