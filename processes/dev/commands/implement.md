---
description: Build the story one acceptance criterion at a time — test first where feasible, tests tagged <ID>:AC-n, decisions recorded, and a stop to ask whenever the criteria are ambiguous.
role: dev
next: review-code explain-change document-change story-complete
phase: 4
argument-hint: "[AC id to start from]"
---

Implement the story on this branch against its acceptance criteria — all of them, and nothing
else. The criteria are the contract; the code is how it is met. Work criterion by criterion so
that every piece of code has a reason a reviewer can check, and every reason has a test.

---

## Step 1 — Load the contract and the context

1. Read `aidlc.yaml`: `work_dir`, `planning_root`, `id_regex`, `build_cmd`, `test_cmd`,
   `memory_file`, `adr_dir`, `high_risk_paths`.
2. Find the id from the branch (`<type>/<ID>-<slug>`) and read
   `<planning_root>/<work_dir>/<ID>/story.md`: sections 3 (criteria), 4 (edge cases) and 6 (notes).
   If there is no story, stop and send the person to `/start-work` — the guardrails will refuse
   generated code anyway.
3. Read `<ID>/test-plan.md` if QA has written one — its test cases are the tests you will need.
4. Read `memory_file` (Gotchas especially) and any ADR the story names. Read `AGENTS.md` for the
   project's non-negotiable rules.
5. Read the code you are about to change, and its existing tests, before writing anything.
   Find the existing pattern for this kind of change and follow it.

If the change touches `high_risk_paths`, say so now: it will need the security review at the end,
and possibly a threat model first (`/threat-model`).

## Step 2 — Build from the approved plan

Read `<ID>/plan.md`: the chosen approach (section 3), the files (section 4), the tests (section 5).
With `plan_gate` on, code is refused until the person has approved it and then allowed only in
the files it lists, so:

- **No plan, or not approved yet:** stop. Run `/plan-change` first (weigh the options, write the
  plan, refine it with the person) and wait for them to type `approve plan`.
- **Approved:** build exactly that plan. For each `AC-n` and edge-case row, note where it is met
  and which test proves it, as the plan says.
- **The plan turns out wrong** (another file, another approach, a dependency): stop, update
  `plan.md`, tell the person what changed and why, and ask them to approve it again. Never route
  around the plan; never write the *Plan approved by* or *Plan fingerprint* lines.

With `plan_gate: off` there is no gate, but the order is the same: plan, show it, then build.

## Step 3 — One criterion at a time

For each `AC-n` in order:

1. **Test first where feasible.** Write the test that proves this criterion and run it: it must
   fail, for the right reason. Where a test-first step is impractical (UI layout, generated
   clients), write the test straight after — but still see it fail by reverting the change once.
2. **Tag the test** with `<ID>:AC-n` — in the test name, an attribute/trait/tag, or a comment on
   the test — whatever is idiomatic in this test framework. If QA's plan has a `TC-n` for it,
   `<ID>:TC-n` is equally good. The trace check reads these tags.
3. **Write the smallest code that makes it pass**, following the existing patterns and held to
   the engineering standard (the `coding-discipline` skill, section 5): the right layer, reused
   helpers, one responsibility per unit, no N+1 or unbounded reads, errors handled where they can
   be acted on. Code a principal engineer would sign, not merely code that passes.
4. **Run the tests** (`test_cmd`, scoped to the affected tests if the command allows).
5. Note the criterion as met, and where.

Then the edge cases in section 4, the same way.

## Step 4 — Stop and ask when the contract is unclear

Stop and ask the person — do not choose silently — when:
- two criteria conflict, or a criterion conflicts with the existing code's behaviour;
- an edge case has no expected behaviour written;
- meeting a criterion needs a change outside the story's scope (another service, a schema
  change, a public contract);
- you find a likely bug in adjacent code.

Write the answer into the story (section 3, 4 or 6) or the Implementation record's
**Decisions taken**, so it is not lost with the conversation.

## Step 5 — What not to do

- No code that no criterion needs: no speculative abstractions, single-implementation
  interfaces, config flags nobody asked for, or catch-and-swallow error handling.
- No weakening or deleting existing tests to make the build pass. If an existing test now fails,
  either the change is wrong or the test encodes old behaviour the story changes — say which.
- No secrets, keys or real customer data in code, tests or fixtures.
- No edits to guardrail files (`.aidlc/`, hooks, CI pipelines, `aidlc.yaml`) — the guardrails
  will refuse, and the right move is to tell the person what change is needed and why.

## Step 6 — Build, test, record

Run `build_cmd` and `test_cmd` in full. Report what ran and what passed. Fill in the story's
Implementation record: branch, what changed (behaviour), **Acceptance criteria status** (each
AC: met / partly / not met, and where), decisions taken, and **What was NOT verified**.
Leave **Developer review** empty — that one belongs to the person.

```
Next: /explain-change - walk the developer through the diff before anything else
```
