---
description: Check the QA side of the Definition of Done — P1 cases executed and passing, trace complete, no open blocking bugs, "not verified" risks read — and record a PASS / PASS_WITH_RISKS / FAIL verdict for QA to sign.
role: qa
next: raise-bug release-plan
phase: 5
argument-hint: "<story id>"
---

Decide, with evidence, whether the story is proven. This is the QA gate of the Definition of Done:
merged code is not done code until someone who did not write it has shown the criteria hold.

**The verdict is the QA person's.** You gather the evidence and propose the verdict; the person
confirms it and their name goes on it. Never write a sign-off name yourself.

---

## Step 1 — Gather the evidence

Read `aidlc.yaml` (`work_dir`, `planning_root`, `trace_mode`, `high_risk_paths`). Read, for `<ID>`:
- `story.md` — criteria, edge cases, and the Implementation record, especially **What was NOT
  verified** and **Acceptance criteria status**;
- `test-plan.md` — every case's *Result* and *Automated* columns, and the execution log;
- any `bug.md` raised against this story (search `<work_dir>` for the story id);
- the PR, if reachable (CI status, security review output for high-risk changes).

## Step 2 — Check each item

| # | Check | Evidence |
|---|---|---|
| 1 | every **P1** case executed and `pass` | plan rows |
| 2 | P2 cases executed, failures understood | plan rows |
| 3 | trace complete: `sh .aidlc/hooks/trace-check.sh --story <ID> --tests` | its output |
| 4 | no open **Critical / High** bug against the story | bug files / tracker |
| 5 | every AC marked **met** in the Implementation record, and QA agrees | record vs. results |
| 6 | the "not verified" list read — each item tested now, or accepted as a risk | list |
| 7 | security review attached if `high_risk_paths` were touched | PR |
| 8 | CI green on the PR | PR |

Mark each **met / not met / unknown**. Unknown is not met.

## Step 3 — Propose the verdict

- **PASS** — every item met.
- **PASS_WITH_RISKS** — every P1 passes and no Critical/High bug is open, but something is
  knowingly untested or a lower-severity bug remains. Each risk is named, and **someone with the
  authority to accept it** (PO or tech lead) is named against it.
- **FAIL** — any P1 failing or not run, a Critical/High bug open, a trace gap on a P1 criterion,
  or an AC not met.

Do not round up. A FAIL now is cheaper than an incident later.

## Step 4 — Record it

Show the proposed section 5 of `test-plan.md` and ask the QA person to confirm or change the
verdict and give their name. Then write it: verdict, P1 counts, trace-check summary, open bugs,
risks accepted and by whom, **Signed off by: <their name> <date>**.

If the tracker is Azure DevOps and the person asks, move the work item state (`az boards
work-item update --state …`) — never without being asked.

```
Next: story done - QA PASS signed by <name>
Next: <developer> fixes <what> - QA FAIL on <items>
```
