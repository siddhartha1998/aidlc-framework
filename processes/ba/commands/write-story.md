---
description: Write one story.md with Given/When/Then acceptance criteria, an edge-case table and a requirement link — the description the story gate requires before any code is generated.
role: ba
next: review-artifact test-plan write-design
phase: 3
argument-hint: "<story id> [FR-n or one-line ask]"
---

Write the contract a developer — or an agent — builds against. The story gate refuses generated
code until this file exists with real acceptance criteria, and the trace check later proves
every criterion is tested. So this file is not paperwork: it is the specification, and section 3
is the part machines read.

**Never invent answers to make the story look complete.** An invented criterion is worse than a
missing one, because it looks settled and gets built. Ask; if nobody knows, write it as a
dependency ("Needs a decision first") and keep the story in `draft`.

---

## Step 1 — Settings, id and source

Read `aidlc.yaml`: `work_dir`, `templates_dir`, `planning_dir`, `id_regex`, `p1_min_acs`
(default 3). You need:

- **The id.** It must match `id_regex`. If the project uses tracker ids (Azure DevOps `12345`,
  Jira `PAY-41`) and the item does not exist yet, ask for the id — do not make one up. Typed
  ids are fine where the project uses them (`TASK-0001`, `BUG-0001`).
- **The source.** An `FR-n` from `<planning_dir>/prd.md` (read it, and the `BR-n` it traces to in `brd.md`), a bug follow-up, tech debt,
  or a compliance item. If none, ask why the story exists; the answer goes in the Requirement row.

If `<work_dir>/<ID>/story.md` already exists, this is a revision: read it, keep its `AC-n` ids,
never renumber (tests are tagged with them).

## Step 2 — Ask what you need, section by section

Follow `<templates_dir>/story-template.md`. Ask only what the source material does not answer:

1. **The ask** — who is it for, what can they do afterwards, and what is the actual outcome?
2. **Scope** — what is in, and what would someone reasonably assume is in and is not?
3. **Acceptance criteria** — for each behaviour: Given (state), When (action), Then (observable
   outcome). Test each one against: *could someone who did not write the code check this?*
   If not, rewrite it or ask.
4. **Edge cases** — always ask about: empty or missing data, permission denied, two users
   changing the same thing, an upstream system failing, a limit being reached. Each gets a row
   with the expected behaviour — or a reason it does not apply.
5. **Dependencies** — blocked by, blocks, decisions needed.
6. **Notes** — the ADR, the memory entry, the file worth reading first. Read `memory_file` and
   name any gotcha that applies to this area.

Priority **P1 needs at least `p1_min_acs` criteria.** If you cannot reach that honestly, say so:
the story is either too small to stand alone or not understood well enough yet.

## Step 3 — Write it

Write `<work_dir>/<ID>/story.md`. Exact format the gates parse:

- the heading `## 3. Acceptance criteria`, followed later by `## 4. …`
- each criterion as `- **AC-n**: **Given** …, **When** …, **Then** ….`
- no template placeholders left (`<state>`, `<action>`) — the gate treats those as unwritten

Fill the metadata table, including **Requirement** and **Written by** (the person, not the
agent). Set **Readiness** to `draft`. Leave the Implementation record empty.

## Step 4 — Check it like a tester would

Before handing over, go through each AC and say how a tester would prove it. Any criterion you
cannot describe a test for is not finished — fix it or flag it now.

## Step 5 — Hand over

Ask the author to read it. Then:

```
Next: /review-artifact <ID> - the story stays draft until it is READY
```
