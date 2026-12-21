---
description: Fix a bug from its bug.md — reproduce it, form and test hypotheses, prove the root cause, fix it with a regression test that fails first, and write the RCA.
role: dev
next: review-code explain-change document-change
phase: 4
argument-hint: "[bug id]"
---

Fix the bug on this branch, properly: the symptom gone is not the goal, the cause gone is. A fix
without a proven root cause is a guess that happens to make one reproduction pass.

---

## Step 1 — Load the bug

Read `aidlc.yaml` (`work_dir`, `planning_root`, `test_cmd`, `build_cmd`, `memory_file`). Find the
id from the branch and read `<planning_root>/<work_dir>/<ID>/bug.md`. Section 2 (observed
behaviour) is the subject of this work. If it is empty or vague, stop and ask for the symptom —
or run `/raise-bug` with the person. Read `memory_file`: this may be a known trap.

## Step 2 — Reproduce

Reproduce it before touching code: run the steps, run the existing tests, or run the failing test
QA wrote for this bug if there is one. Do not write code or tests yet: the developer's regression
test is part of the fix, so it is planned and approved with it (step 5). Record the attempt in the
bug's **Investigation log**.

If you cannot reproduce it, say so and say what you tried. Do not fix what you cannot see;
propose what extra information would help (logs, data, environment, exact version).

## Step 3 — Hypothesise and test, one at a time

For each hypothesis: state it, state what evidence would confirm or kill it, gather that
evidence (read the code path, read the logs, run a narrower existing test, use the debugger, check
the data), and record
the result in the Investigation log — including the dead ends. The next person learns more from
what was ruled out than from the answer.

Do not change code or tests while still hypothesising: with `plan_gate` on, edits wait for the
approved plan.

## Step 4 — Prove the root cause

The root cause is the condition that, if it had not existed, would have prevented the bug — and
the explanation must account for *every* observed symptom, including the frequency
("intermittent" needs an explanation too). "A null reference" is a symptom; *why* the value was
null, and why nothing stopped it, is the cause.

Ask: where else does this cause apply? The same mistake is often in sibling code.

## Step 5 — Fix it

0. **Plan the fix first.** With the root cause proven, run `/plan-change`: the fix options
   (where to fix, at what cost), the chosen one, the files (the regression test file included) and
   the regression test. The developer approves it (`approve plan`); with `plan_gate` on, code and
   tests are refused until then, and allowed only in the files the plan lists.
1. Write the regression test (or adopt QA's) and watch it fail.
2. Make the smallest fix at the cause, not at the symptom's location.
3. The test passes. **Revert the fix and confirm it fails again**, then restore — a test that
   passes either way is not covering this bug.
4. Tag the test `<ID>:regression` (or the project's equivalent) so it is traceable.
5. Run `build_cmd` and `test_cmd` in full.
6. If sibling code has the same defect, say so; fix it here only if it is in scope, otherwise
   propose a follow-up bug.

## Step 6 — Write the RCA and the fix record

In `bug.md`:
- **Section 6** — what the root cause actually was; why it was not caught; how long it was live
  (use `git log` / `git blame` on the cause); what stops it recurring (the test at minimum; a
  type, constraint or invariant is better; "be more careful" is not a control).
- **Section 7** — what changed in behaviour, what was tested, the blast radius.
- **Section 8** — what was **not** verified.

Propose a `/remember` entry if this is a trap others could fall into.

```
Next: /explain-change - walk the developer through the fix and its root cause
```
