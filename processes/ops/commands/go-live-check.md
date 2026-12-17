---
description: Run the GO / NO-GO checklist for a release — CI, QA sign-offs, security reviews, rehearsed migrations and rollback, monitoring, on-call, change approval — and record the verdict a named person signs.
role: ops
next: release-plan incident
phase: 7
argument-hint: "<version>"
---

Decide whether the release goes out, on evidence. The checklist exists because the pressure to
release is highest exactly when judgement is worst.

**The agent never signs.** You gather the evidence and propose GO or NO-GO; a named person with
the authority to approve releases makes the call and their name is recorded. An approval the agent
could give itself is no approval.

---

## Step 1 — Load the release

Read `aidlc.yaml` (`release_dir`, `work_dir`, `planning_root`, `high_risk_paths`). Read
`<release_dir>/<version>.md`. If it does not exist, stop: `/release-plan <version>` comes first.

## Step 2 — Check each item, with evidence

| # | Check | How to verify | Result |
|---|---|---|---|
| 1 | CI green on the exact commit being released | pipeline run for that commit | |
| 2 | every in-scope story has QA **PASS** or **PASS_WITH_RISKS** with accepted risks | `test-plan.md` section 5 per story | |
| 3 | no open Critical / High bug against in-scope items | bug files / tracker | |
| 4 | security review attached for every item touching `high_risk_paths`; threat-model findings resolved or accepted | PRs, threat models | |
| 5 | commits without a work item explained or excluded | release plan §1 | |
| 6 | migrations rehearsed on production-like data; duration and locking known | release plan §3 | |
| 7 | rollback plan written **and rehearsed** (or the risk explicitly accepted) | release plan §4 | |
| 8 | secrets / certificates / config in place in the target environment | ops confirmation | |
| 9 | monitoring and alerts cover the changed paths; dashboards named | release plan §5 | |
| 10 | on-call / support named for the release window and the day after | person | |
| 11 | change approval obtained (CAB / client / partner, as this project requires) | reference | |
| 12 | communications ready (users, support, partners) | release plan §6 | |
| 13 | release window agreed; no conflicting change in the same window | calendar / person | |

Each item: **met / not met / n/a (why) / unknown**. Unknown is not met. Ask the person for what
only they can confirm (approvals, on-call) — do not assume.

## Step 3 — Propose the verdict

- **GO** — all met or n/a.
- **GO WITH CONDITIONS** — only non-critical items open, each with a named owner and a deadline
  before the window, and the approver accepting them.
- **NO-GO** — any of 1, 2, 3, 4, 6 or 7 not met without an explicit, named acceptance; or the
  approver says no.

## Step 4 — Record

Show the filled checklist and the proposed verdict. Ask the approver to confirm the verdict and give
their name. Write section 7 of `<release_dir>/<version>.md`: the checklist, **Verdict**, conditions,
**Approved by: <name>, <role>, <date-time>**. Do not trigger a deployment or create a tag.

```
Next: deploy <version> in the agreed window - GO approved by <name>
Next: resolve <items> - NO-GO
```
