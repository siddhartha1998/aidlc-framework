---
description: Before any code, think through at least two approaches (performance, scalability, maintainability), choose the best, and write the implementation plan the developer refines and approves - the plan gate refuses code until they type "approve plan".
role: dev
next: implement debug
phase: 4
argument-hint: "[what to plan, if not the whole story]"
---

Write the implementation plan for the work item on this branch: what will change, why this way and
not another, which files, which tests. The developer reads it, shapes it with you, and approves it
before a line of code exists. That is the point: they see what is changing before it changes, and
the best solution is chosen on purpose, not by whichever came to mind first.

The plan gate enforces it: with `plan_gate` on, code edits are refused until the plan is approved,
and then allowed only in the files the plan lists.

---

## Step 1 — Load the contract and the code

1. Read `aidlc.yaml`: `work_dir`, `planning_root`, `id_regex`, `templates_dir`, `memory_file`,
   `codemap_file`, `adr_dir`, `high_risk_paths`.
2. Find the id from the branch (`<type>/<ID>-<slug>`). Read `<planning_root>/<work_dir>/<ID>/story.md`
   (sections 3 criteria, 4 edge cases, 6 notes) or `bug.md` (the symptom; for a bug, reproduce and
   find the root cause with `/debug` first - a plan for a fix needs the cause, not the symptom).
   No description: stop and send the person to `/start-work`.
3. Read `memory_file` (Gotchas), `codemap_file`, the ADRs the story names and `AGENTS.md`.
4. Read the code the change will touch and its tests. Find how this codebase already solves this
   kind of problem: the best option usually extends an existing pattern.
5. If `<ID>/plan.md` exists, you are refining it: read it, and keep what the person already agreed.

## Step 2 — Think before you choose

Work out at least **two genuinely different approaches**: options you would defend, not a straw
man next to the favourite. For each one, be concrete:

- **Performance**: the cost per call. Time and space complexity, database queries (N+1?), I/O,
  network round trips, allocations on the hot path, what can be cached and what must not be.
- **Scalability**: what happens at 10x the data, the users and the concurrency. Locks and
  contention, unbounded collections, pagination, background work, horizontal scaling, limits.
- **Maintainability**: does it fit the existing patterns and layering? New dependencies? How much
  code, how testable, how easy to change when the next story comes?
- **Fit with this project**: the ADRs, the code standard, the module and layer this belongs in,
  the helpers it should reuse (error type, logger, client, validation). An option that brings a
  second way of doing what the codebase already does pays for it in every later story.
- **Risk**: what it touches that others depend on; security (`high_risk_paths`, input handling,
  secrets); migrations and backward compatibility.

Then choose. Prefer the simplest option that meets the criteria **and** holds up at the expected
scale: not the cleverest, and not the quickest to type. Say what the choice trades away.

Before you show it, review it as a principal engineer on this team would (the `coding-discipline`
skill, section 5): Is this where the codebase would put it? Is any part speculative, there "in
case"? Would it survive 10x the data and the load without a rewrite? Is a business rule
duplicated, a public contract broken, an error swallowed? Can it be rolled back? Fix the plan
until the answer is one you would defend in a design review. A decision
that outlives this change (a new dependency, a schema, a public contract) also needs an ADR: say
so, and suggest `/write-adr`.

## Step 3 — Write the plan

Write `<planning_root>/<work_dir>/<ID>/plan.md` from `<templates_dir>/plan-template.md`:

1. **Goal and scope**: the behaviour to achieve, the criteria it covers, the constraints, what is
   out of scope.
2. **Options considered**: one `### Option` heading each, with How it works, **Performance**,
   **Scalability**, **Maintainability** and **Risk** written out.
3. **Chosen approach and why**, and the design decisions that follow from it.
4. **Files to change**: every file to create, change or delete, **tests included**, one bullet each:
   `` - `src/orders/OrderService.cs` — change: batch the lookups ``. The agent may write only these
   files once the plan is approved, so be complete; a folder (`src/orders/`) or a glob covers what
   is inside it, but prefer named files: the person approves what they can see.
5. **Tests**: each `AC-n` → the test that proves it, tagged `<ID>:AC-n`.
6. **Risks, rollback** and what is not verified.

Leave section 7 (**Plan approved by**, **Plan fingerprint**) empty. The approval writes it; an agent
writing it is refused.

## Step 4 — Show it and refine it with the person

Give the person a short summary in chat, not the whole file:

```
Plan for <ID> — <one line>
Options: A) <name> - <one-line trade-off>   B) <name> - <one-line trade-off>
Chosen: <A or B>, because <reason>
Files: <n> - <the main ones>
Tests: <how the criteria are proven>
Full plan: <path>
```

Ask what they would change. Apply each change to `plan.md` and show what moved. When they are
satisfied, tell them how to approve it:

```
To approve this plan, type:  approve plan
```

Do not write any code in this workflow, and do not approve the plan for them: the approval is the
person's, typed in the chat. If `plan_gate` is `off`, the plan is still the right first step; say
that no approval will be checked.

## Step 5 — After approval

Once they approve, build it with `/implement` (or, for a bug, the fix step of `/debug`). If the work
shows the plan was wrong - another file, another approach - stop, update `plan.md`, say what changed
and why, and ask them to approve it again. Any change to the plan withdraws the approval; that is
on purpose.

```
Next: approve plan (the person) - then /implement builds exactly this plan
```
