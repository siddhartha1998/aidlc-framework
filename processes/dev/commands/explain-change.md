---
description: Walk the developer through everything the agent generated — grouped by purpose, mapped to acceptance criteria, with unrequested code and doubts flagged — so their review actually happens.
role: dev
next: document-change story-complete
phase: 4
---

Walk the developer through everything you generated, so they can review it properly.

This exists because the developer signs the PR, not you. They are accountable for code you
wrote, which means they have to understand it — and a 600-line diff with no guide gets skimmed,
not read. Your job here is to make the review **cheap enough that it actually happens**, and to
point at the parts most likely to be wrong rather than the parts easiest to explain.

Run this before `/story-complete`. It ends with a handover, and the next move is theirs.

---

## Step 1 — Establish what changed

```sh
git status --short
git diff --stat
git diff
```

Read the whole diff, including anything written in an earlier session. If the branch already has
commits, include those: `git diff <base>...HEAD` (base = `default_branch` from `aidlc.yaml`, or
the remote default). Read the story (`<planning_root>/<work_dir>/<ID>/story.md` or `bug.md`).

## Step 2 — Describe each change, grouped by purpose

Not file by file — by **what it is for**. For each group:

- **What it does**, in behaviour terms a reviewer can check against the story.
- **Which acceptance criterion it serves**, by id. If none, say so — step 3 deals with it.
- **Why this approach**, when there was a real choice. Not "I used a repository pattern" but the
  constraint that made it the right choice here.

One or two sentences per group. The developer has the diff open.

## Step 3 — Flag what you added that nobody asked for

**This is the section that earns the command.** Models over-produce: defensive checks for states
that cannot occur, error handling that swallows, an interface with one implementation, a
configuration flag nobody requested, a helper used once.

Go through your own diff for anything that **no acceptance criterion requires**, and list it:

```
Added but not required by any criterion:
  - <thing> — <why it is not needed>. Probably delete.
```

Recommend deletion where you believe it. Do not defend it because you wrote it. Unrequested code
still has to be read, tested and maintained, and it is cheapest to remove *now*.

## Step 4 — Flag what you are unsure about

Be specific and honest. The useful form names the doubt:

- "I could not find an existing helper for this, so I wrote one — there may be a convention I missed."
- "AC-1 says X, but the edge-case table does not cover Y; I assumed Z."
- "This follows the pattern in <other feature>, whose rules may not be the same."

"Everything looks good" tells the developer nothing.

## Step 5 — Check against this project's known traps

Read the **Gotchas & Bugs** section of `memory_file` (from `aidlc.yaml`) and the non-negotiable
rules in `AGENTS.md`. Say which apply to this change and whether you respected each. If the
change touches `high_risk_paths` or an area governed by an ADR in `adr_dir`, name the ADR and
say whether you followed it.

## Step 6 — Tell them where to look first

Rank it. Three items, most-likely-wrong first, with file:line:

```
Look at these first:
  1. <file:line> — <why this is where it is most likely wrong>
  2. <file:line> — <…>
  3. <tests> — <e.g. not mutation-checked>
```

## Step 7 — Hand over, and stop

End with the handover, then **stop**. Do not continue to `/story-complete` in the same turn: the
point of this command is that a human looks at the code before it moves on.

```
Over to you. Read the diff, especially the three above. Tell me what to change, what to delete,
and what you disagree with. When you are satisfied, write what YOU checked into the story's
"Developer review" field.
```

```
Next: review the diff yourself - you sign the PR, not me
```
