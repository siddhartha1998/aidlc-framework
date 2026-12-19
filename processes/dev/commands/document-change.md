---
description: Review the change against its acceptance criteria, apply what the review finds, then write the feature document's change-log entry — in that order.
role: dev
next: story-complete review-code
phase: 4
---

Run the review-and-document step for the current change, on demand.

This is the same check the documentation gate applies at the end of an agent turn, invoked
deliberately instead of waiting for it. Use it when you have been editing by hand, when the agent
session was lost, or when you simply want the step done now. The order matters: review, fix,
*then* document — a document written before the review describes code that is about to change.

---

## Step 1 — Find what is outstanding

```sh
sh .aidlc/hooks/doc-check.sh
```

It reads the **working tree** (staged, unstaged and untracked), so it sees hand-written changes
too. It reports and never blocks. If it says *"No feature source changed"* or *"All changed
features are documented"*, say so and stop. If the project has no feature-document mapping
(`feature_source_pattern` empty in `aidlc.yaml`), document in the place `AGENTS.md` names
instead, and say so.

## Step 2 — Identify the work item

Find the id from the branch name (`<type>/<ID>-<slug>`), or from `.aaid-story` if a person has
set one, and read `<planning_root>/<work_dir>/<ID>/story.md` (or bug.md). You need section 3
(acceptance criteria) and section 4 (edge cases).

If there is no story, say so plainly. Document what the change does anyway, but flag that it was
built without criteria — that is what the process exists to prevent, and it should be visible.

## Step 3 — Review the code FIRST

Read every changed file in the outstanding areas and check it against:

- each acceptance criterion — does the code actually satisfy it, or only appear to?
- each edge case — is it handled, or merely not crashed on?
- the project's non-negotiable rules in `AGENTS.md` and the gotchas in `memory_file`.

State what you checked and what you found. **"Looks fine" is not a review.** If you found
nothing, name the specific things you looked for.

## Step 4 — Apply what the review turned up

Fix it now, before writing anything down. If you genuinely found nothing, say that explicitly.

## Step 5 — Write the document, last

For each outstanding area, create or update the feature document (`feature_doc_path` in
`aidlc.yaml`, default `docs/features/<area>.md`), from `<templates_dir>/feature-doc-template.md`
if it does not exist. Add a change-log entry at the top:

- **What changed** — in behaviour, not file names.
- **Why** — the acceptance criteria it satisfies, by id (for a bug: the root cause).
- **Tested** — what ran and what it proved. Name the tests, not the command.
- **Self-review** — what you checked in step 3 beyond the tests.
- **Not verified** — the honest part. "Builds clean" is not "works".

Also update the **Business rules** table if a rule changed. That table is what the next developer
reads first, and it is the part that rots.

If the change added, moved or removed a module, an entry point or a "where to add" pattern,
update the matching rows of `<codemap_file>` (`codemap_file` in `aidlc.yaml`, default
`docs/codemap.md`) and its *Last refreshed* date. Change only those rows; if the file does not
exist, say that `/map-codebase` would create it rather than writing one here.

## Step 6 — Confirm

Re-run `sh .aidlc/hooks/doc-check.sh`; it should report everything documented. Summarise: what you
reviewed, what you changed as a result, what you documented, what remains unverified. Do not
claim the change is "done" on the strength of a successful build.

```
Next: /story-complete - verify every criterion and fill in the story record
```
