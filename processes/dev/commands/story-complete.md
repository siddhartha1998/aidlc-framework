---
description: Close out a story — walk every criterion and edge case, run build, tests, code and security standards and the trace check, get an independent code review, document, and record honestly.
role: dev
next: create-pr review-code
phase: 4
---

Close out a story: verify it, review it, document it, record it. Run this when you believe the
work is finished — after the developer's own review, before `/create-pr`.

Every command and path comes from `aidlc.yaml` (`build_cmd`, `test_cmd`, `work_dir`,
`planning_root`, `high_risk_paths`, `trace_mode`). The scripts are the same ones pre-commit and CI
run, so anything they find now is something that would have failed later.

---

## Step 0 — Has the developer reviewed it?

Read the **Developer review** field in the story's Implementation record. If it is empty, stop
and say so — your review is not theirs, and `/create-pr` will refuse anyway. Point them at
`/explain-change`.

## Step 1 — Walk every acceptance criterion

Take section 3 of `<planning_root>/<work_dir>/<ID>/story.md` **one criterion at a time**. For
each: the id, where in the code it is satisfied (file and symbol), and how you know — a test (by
name), a run you performed, or an argument from the code.

Mark each **met**, **partly met** or **not met**. Do not summarise the set. A criterion nobody can
point at in the code is not met, however finished the feature feels.

## Step 2 — Walk the edge cases

Same treatment for section 4. "It would not crash" is not "it is handled" — the table says what
the behaviour should be; check for that behaviour.

## Step 3 — Build and test

Run `build_cmd`, then `test_cmd`. Report what ran and what passed. If a criterion from step 1 has
no test, name it — that gap is the useful output, not the green tick.

Mutation-check the important ones: revert the change, confirm the test fails, restore. A test
that passes before *and* after the change tests nothing.

## Step 4 — The standards the commit hook and CI will apply

```sh
git add -A        # only after showing the person what is being staged
sh .aidlc/hooks/code-standard.sh --staged
sh .aidlc/hooks/security-check.sh --staged
sh .aidlc/hooks/trace-check.sh --story <ID> --tests
```

Fix what they report. For the trace check: every `AC-n` should be named by a `TC-n` in QA's
test plan and by a tagged test (`<ID>:AC-n` or `<ID>:TC-n`). If QA has not written the plan yet,
report the gap rather than writing their plan for them.

## Step 5 — Independent code review

If your agent can run a read-only reviewer subagent, use the **code-reviewer** agent on the diff,
and the **security-reviewer** agent as well if any changed path matches `high_risk_paths` (or
touches authentication, authorisation, payments, cryptography, PII or migrations). If it cannot,
do the review yourself, explicitly, against this checklist — and say it was a self-review:

1. Criteria coverage — each AC: the code, and the test that proves it.
2. Surplus — code no criterion needs. Recommend deletion.
3. The project's traps — `AGENTS.md` rules and `memory_file` gotchas that apply.
4. Existence — every API, method and config key the change calls exists (search for it).
5. Tests — each new test would fail without the change.
6. Security — input validation, authorisation on every new entry point, no secrets in code or
   logs, no sensitive data (card numbers, credentials, personal data) logged.

## Step 6 — Apply what the review found

Fix it now. If a fix is large enough to change the design, say so and stop — that is a
conversation, not a cleanup. If you found nothing, say so and name what you checked.

## Step 7 — Feature document

Run `/document-change` if `sh .aidlc/hooks/doc-check.sh` reports anything outstanding.

## Step 8 — Record it

In the story's Implementation record: branch; what changed; **Acceptance criteria status** from
step 1; decisions taken; and **What was NOT verified** — write that field honestly, it is the one
the next person relies on. Tick only the Definition of Done items that are genuinely done.
Leave **Developer review** alone. That one is theirs.

## Step 9 — Report and hand off

Criteria met and not met, what the review changed, what you documented, what remains
unverified. Propose the commit (Conventional Commits, see the project's git standard):

```sh
git commit -m "<type>(<scope>): <what changed> (#<ID>)"
```

**Do not call the story done if step 1 left any criterion unmet.** Say which one and what is left.

```
Next: /create-pr - all N criteria met
Next: fix AC-3 (<what is wrong>) - story not closeable yet
```
