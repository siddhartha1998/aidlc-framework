# Test plan — <STORY-ID> <title>

| | |
|---|---|
| **Story** | `<work_dir>/<STORY-ID>/story.md` |
| **Written by** | `<QA name>` |
| **Date** | `<YYYY-MM-DD>` |
| **Environment(s)** | where these cases are executed |

> **Machine-read.** `.aidlc/hooks/trace-check.sh` reads every table row that names a `TC-n`
> and the `AC-n` ids on the same row. Keep one test case per row, and keep the AC ids in the
> "Traces to" column. A criterion no row names is reported as a gap.

## 1. Test cases

Types: `happy` · `negative` · `edge` · `boundary` · `security` · `regression`.
Priority: `P1` must pass to sign off · `P2` should · `P3` nice to have.

| TC | Traces to | Type | Pri | Preconditions | Steps (Given / When / Then) | Expected | Automated | Result |
|---|---|---|---|---|---|---|---|---|
| TC-1 | AC-1 | happy | P1 | | **Given** … **When** … **Then** … | | no | not run |
| TC-2 | AC-1 | negative | P1 | | | | no | not run |
| TC-3 | AC-2, Edge: permission denied | security | P1 | | | | no | not run |

*Automated*: `no` · `yes — <test name or file>` (the test carries the tag `<STORY-ID>:TC-n`).
*Result*: `not run` · `pass` · `fail — BUG-nnn` · `blocked — <why>`.

## 2. Coverage

| Criterion / edge case | Test cases | Gap? |
|---|---|---|
| AC-1 | TC-1, TC-2 | |
| AC-2 | TC-3 | |
| Edge: empty data | | **gap — <why, or the TC to add>** |

> Every AC and every row of the story's section 4 appears here. An honest gap is a finding;
> a hidden one is a defect waiting for production.

## 3. Not covered by this plan

> What this plan deliberately does not test, and why: performance, other browsers, other
> tenants, data volumes. The reader decides whether that risk is acceptable — they cannot if
> it is not written down.

## 4. Execution log

| Date | Build / commit | Executed by | Cases run | Pass | Fail | Notes |
|---|---|---|---|---|---|---|
| | | | | | | |

## 5. QA sign-off

> Written by `/qa-signoff`. The verdict is the QA person's, recorded with their name.

- **Verdict**: `PASS` / `PASS_WITH_RISKS` / `FAIL`
- **P1 cases**: <n executed / n passed>
- **Trace check**: <output summary of trace-check.sh --story <ID> --tests>
- **Open bugs**: <ids and severity, or none>
- **Risks accepted**: <for PASS_WITH_RISKS: what, and who accepted it>
- **Signed off by**: <name>  <date>
