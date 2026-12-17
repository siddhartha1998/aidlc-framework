---
description: Automate the story's test-plan cases in the project's own test framework, tag each test <ID>:TC-n, run them, and record Automated and Result in the plan.
role: qa
next: trace-check qa-signoff
phase: 5
argument-hint: "<story id> [TC ids]"
---

Turn the test plan into automated tests that keep proving the criteria after everyone has moved
on. Each automated test carries the tag `<ID>:TC-n`, which is what lets the trace check prove an
acceptance criterion is covered by code, not just by a document.

---

## Step 1 — Settings and the plan

Read `aidlc.yaml`: `work_dir`, `planning_root`, `test_cmd`, `e2e_cmd`, `stacks`, `trace_test_globs`.
Read `<planning_root>/<work_dir>/<ID>/test-plan.md` and the story. If there is no plan, stop:
`/test-plan <ID>` comes first. Automating cases nobody planned produces coverage of whatever was
easy, not of what was asked.

Pick the cases: the ones the person named, else every `P1` with *Automated* = `no`, then `P2`.

## Step 2 — Learn the project's test conventions

Before writing a test, find how this codebase already tests:
- the framework and runner (read the stack confs in `.aidlc/stacks/` and the existing test files);
- where unit, integration and end-to-end tests live — they must match `trace_test_globs` or the
  trace check will not see them;
- fixtures, factories, test data builders, mocks / fakes already in use;
- how tests are named and tagged (attributes, traits, markers, describe blocks).

Follow those conventions. Do not introduce a new test framework or library without asking.

## Step 3 — Choose the level per case

The lowest level that proves the case honestly:
- **unit** — a rule or calculation in isolation;
- **integration / API** — behaviour across the boundary the criterion talks about (an endpoint,
  a database constraint, a message);
- **end-to-end / UI** — only when the criterion is about what the user sees or does across screens.

Security and permission cases belong at the API level at least — a hidden button is not an
authorisation check.

## Step 4 — Write and tag

For each case:
1. Write the test with Given / When / Then structure mirroring the plan.
2. Tag it **`<ID>:TC-n`** in the idiomatic place: the test name or display name, a tag /
   trait / marker / category attribute, or a comment directly on the test. Exact string, case
   insensitive.
3. Use test data that is obviously fake. Never real card numbers (use the scheme's published test
   PANs), real customer data, or real credentials.
4. Assert the *expected* result from the plan — not whatever the code currently returns.

## Step 5 — Run

Run the new tests (`test_cmd`, or `e2e_cmd` for end-to-end), then the full suite. For each new test
confirm it can fail: break the assertion or revert the relevant code briefly. A test that cannot
fail proves nothing.

If a test fails because the **code** is wrong, that is a finding, not a test to adjust: record it
and offer `/raise-bug`.

## Step 6 — Record and verify the trace

Update the plan's rows: *Automated* = `yes — <test file / name>`; *Result* = `pass`, `fail —
BUG-nnn` or `blocked — <why>`. Add an Execution log row. Then:

```sh
sh .aidlc/hooks/trace-check.sh --story <ID> --tests
```

```
Next: /qa-signoff <ID> - <n> cases automated, <n> passing
```
