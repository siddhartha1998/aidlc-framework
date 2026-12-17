---
description: Independent review of the current change, any time during the build — against the work item's acceptance criteria, this project's rules and its security-sensitive paths. Reports findings; changes nothing.
role: dev
next: explain-change document-change story-complete
phase: 4
argument-hint: "[path or area to focus on]"
---

Review the change on this branch as someone who did not write it. You are not here to approve
it; you are here to find what the author — the person or the agent — missed, while it is still
cheap to fix. Run it as often as you like: after `/implement`, after `/debug`, or after a
hand-written change. `/story-complete` runs the same review once more at the end.

---

## Step 1 — What changed, and against what

1. Read `aidlc.yaml`: `work_dir`, `planning_root`, `high_risk_paths`, `memory_file`,
   `default_branch`.
2. The change: `git status --short`, `git diff <default_branch>...HEAD` and the uncommitted
   `git diff`. If an argument names a path or area, review that part first, and say so.
3. The contract: the id from the branch (`<type>/<ID>-<slug>`) and
   `<planning_root>/<work_dir>/<ID>/story.md` (or `bug.md`): sections 3 and 4. If there is no
   work item, review against the stated intent of the change and say there was no contract.

## Step 2 — Independent review

If your agent can run a read-only reviewer subagent, use the **code-reviewer** agent on the diff,
and the **security-reviewer** agent as well if any changed path matches `high_risk_paths` (or
touches authentication, authorisation, payments, cryptography, personal data or migrations).
If it cannot, review it yourself, explicitly, against this checklist — and say it was a
self-review:

1. **Criteria coverage** — each AC-n: the code that meets it and the test that proves it
   (tests tagged `<ID>:AC-n` or `<ID>:TC-n`). Then the edge cases in section 4.
2. **Surplus** — code no criterion needs. Recommend deletion.
3. **This project's traps** — the `AGENTS.md` rules and `memory_file` gotchas that apply.
4. **Existence** — every API, method, package and config key the change uses exists (search).
5. **Tests** — each new test would fail without the change; no test weakened, skipped or deleted.
6. **Security** — input validated, authorisation on every new entry point, no secrets in code or
   logs, no personal or payment data logged.

## Step 3 — Report

A ranked list, each finding with `file:line`:

- **Blocking** — wrong behaviour, a criterion not met, a security problem, a missing test.
- **Should fix** — surplus, a project rule broken, an unclear name or error path.
- **Consider** — style and idiom.

Then **What I could not verify** (environments, integrations, data the review could not reach).

Do not edit any file in this workflow. Offer to fix the blocking findings next, one at a time,
and let the person choose.

Next: <fix the blocking findings | /explain-change> - <n> blocking, <n> should-fix
