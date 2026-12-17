---
description: Run the traceability check (requirement → AC → test case → tagged test code) for a story, the branch or the whole backlog, and explain each gap and how to close it.
role: qa
next: automate-tests qa-signoff
phase: 5
argument-hint: "[story id | --branch | --all] [--tests]"
---

Prove the chain: every acceptance criterion is named by a test case, and (with `--tests`) every
criterion is reached by a tagged automated test. A criterion no test names is a criterion nobody
has proved, however finished the feature looks. CI runs the same check on every pull request.

---

## Step 1 — Run it

Read `aidlc.yaml` for `trace_mode` (`off` / `warn` / `enforce`) and `trace_test_globs`. Then, as
asked:

```sh
sh .aidlc/hooks/trace-check.sh --story <ID>            # AC → test plan
sh .aidlc/hooks/trace-check.sh --story <ID> --tests    # … → tagged test code as well
sh .aidlc/hooks/trace-check.sh --branch --tests        # the work item named by this branch
sh .aidlc/hooks/trace-check.sh --all                   # every story with criteria
```

Default to `--story <ID> --tests` if an id was given, else `--branch --tests`.

## Step 2 — Explain every gap

For each `GAP` line, say what it means and the fix — and who owns the fix:

| Output | Means | Fix | Owner |
|---|---|---|---|
| `no test-plan.md` | nothing traces this story | `/test-plan <ID>` | QA |
| `no test case traces to: AC-n` | the plan has no row naming AC-n | add a `TC-n` row whose *Traces to* names it; often just a missing id in an existing row | QA |
| `no test code tagged for: AC-n(TC-x,TC-y)` | no test file contains `<ID>:AC-n` or `<ID>:TC-x` | automate the case (`/automate-tests`) or tag the existing test | QA / Dev |
| `no acceptance criteria - skipped` | the story has no `AC-n` bullets in section 3 | `/write-story` | BA |

Common false gaps, and how to tell:
- **The test exists but is outside `trace_test_globs`** — find it (search the repo for the tag)
  and either move it or propose adding its folder to `trace_test_globs` (a person edits
  `aidlc.yaml`).
- **The test is not committed** — the check reads tracked files only (`git ls-files`).
- **The tag is slightly different** — it must contain `<ID>:AC-n` or `<ID>:TC-n` exactly (case
  insensitive). `AC1`, `AC 1` or `<ID> AC-1` do not match.

## Step 3 — Report

The result line, each gap with its owner, and whether CI will block (`trace_mode: enforce`) or
warn. Do not edit the plan or the tests from this command — it reports; `/test-plan` and
`/automate-tests` fix.

```
Next: /automate-tests <ID> - <n> criteria have no tagged test
Next: /qa-signoff <ID> - trace is complete
```
