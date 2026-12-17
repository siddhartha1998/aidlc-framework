---
description: Write the story's test plan — TC-n cases traced to every acceptance criterion and edge case, in the table format the trace check reads, with an honest gap table.
role: qa
next: automate-tests trace-check
phase: 3-5
argument-hint: "<story id>"
---

Write the proof plan for one story, from its acceptance criteria — ideally before or while the
developer builds, from the same contract. The plan is the second link of the traceability chain
(AC → TC → test code), and `.aidlc/hooks/trace-check.sh` reads it mechanically. So its format
matters as much as its content.

You are writing tests for criteria, not for code. If the code exists, do not read it to decide
what to test — that tests what was built, not what was asked for.

---

## Step 1 — Settings and the contract

Read `aidlc.yaml`: `work_dir`, `planning_root`, `templates_dir`. Read
`<planning_root>/<work_dir>/<ID>/story.md` in full — sections 3 (criteria) and 4 (edge cases)
especially — and the PRD requirement it traces to.

If a criterion is not testable as written (no observable outcome, an undefined term, two
behaviours in one), **do not quietly reinterpret it.** List it as a finding for the BA and, if the
story is not yet `ready`, suggest `/review-artifact`. QA owns the proof, the BA owns the criteria.

If `test-plan.md` already exists, this is a revision: keep existing `TC-n` ids (tests are tagged
with them), add new ones after the highest.

## Step 2 — Derive the cases

For **each** `AC-n`, at least:
- one **happy** case — the criterion exactly as written;
- one **negative** case — the nearest thing that must *not* happen;
- **boundary** cases wherever there is a number, a limit, a date, a length or a list.

For **each row** of the edge-case table: at least one case asserting the expected behaviour in
that row.

Then add, where they apply: **security** (another user's or tenant's data, missing permission,
tampered input), **regression** (behaviour near the change that must not move), and anything in
`memory_file` Gotchas for this area.

Priority: `P1` — must pass to sign off (every AC's happy path, every security case, every
money-moving or data-changing path); `P2` — should; `P3` — nice to have.

## Step 3 — Write it in the machine-read format

Write `<planning_root>/<work_dir>/<ID>/test-plan.md` from
`<templates_dir>/test-plan-template.md`. The rules the trace check depends on:

- **one test case per table row**;
- the row starts with `| TC-n |`;
- the **Traces to** column names every `AC-n` the case proves (`AC-2, AC-3`), and/or the edge
  case (`Edge: permission denied`);
- ids are never renumbered.

Steps in Given / When / Then, expected result observable by someone who did not write the code.
*Automated* starts `no`; *Result* starts `not run`.

## Step 4 — Coverage table and gaps

Fill section 2: every AC and every edge-case row, the TCs that cover it, and an explicit **gap**
where none does, with the reason. Fill section 3 (what this plan does not test — performance,
other browsers, volumes) honestly.

Then run:

```sh
sh .aidlc/hooks/trace-check.sh --story <ID>
```

It must report every criterion traced. If it reports a gap, fix the table (a missing AC id in the
Traces-to column is the usual cause) or record the gap as deliberate.

## Step 5 — Hand over

Summarise: case count by type and priority, any untestable criteria raised to the BA, the gaps.

```
Next: /automate-tests <ID> - <n> P1 cases to automate
Next: BA to clarify AC-<n> - not testable as written
```
