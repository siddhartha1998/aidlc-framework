# QA guide — test plans, traceability, bug intake, sign-off

**Audience: QA engineers.** You own the proof: test plans, automation, bug intake and sign-off.

You have two jobs. The familiar one is writing and running test plans. The one with more
leverage is reading acceptance criteria **before** development starts. A criterion you cannot
test is one the developer cannot build correctly either, and finding that now costs a
conversation, not a sprint.

Workflow names below are agent-neutral. Run them as follows:
- `/test-plan` in Claude Code and Cursor
- `/test-plan` in Antigravity CLI (`/aidlc:test-plan` in legacy Gemini CLI)
- the `test-plan` prompt in Copilot
- in Codex or any other agent, say "run the test-plan workflow"

---

## 1. What you own, and what you don't

| You own | Workflow |
|---|---|
| Reviewing criteria for testability before the sprint | `review-artifact` (Tester lens), or just read section 3 |
| The test plan: `<work_dir>/<ID>/test-plan.md` | `test-plan` |
| Automated tests that trace to criteria | `automate-tests` |
| The traceability check | `trace-check` |
| Bug intake: `<work_dir>/<BUG-ID>/bug.md` | `raise-bug` |
| Sign-off: PASS / FAIL with evidence | `qa-signoff` |

**Not yours:** rewriting criteria (raise it with the BA), starting or closing stories, feature
documents in the service repo, or assignees and hours (Azure DevOps).

## 2. Review the criteria before anyone builds

When a story is proposed for a sprint, read section 3 and ask of each criterion:
- **Can I observe this?** "The data is correct" cannot be observed. "Only users in the
  requester's outlet are returned" can.
- **Do I know what to set up?** If the *Given* does not tell you what state to create, the
  criterion is underspecified.
- **Would two testers agree on pass or fail?** If not, it will be argued about at review.

Then read section 4, the edge cases. Missing rows are your best catch: the empty list, the
permission denied, the concurrent update, the upstream timeout.

Raise these with the BA **now**. This is the highest-value thing QA does in the whole process,
and it happens before any testing. It is also item 8 of the Definition of Ready.

## 3. Write the test plan

`test-plan` writes `<work_dir>/<ID>/test-plan.md`, a separate file from the story, so there is
exactly one copy to keep current.

| TC | Traces to | Type | Priority | Given / When / Then | Expected | Automated | Result |
|---|---|---|---|---|---|---|---|
| TC-1 | AC-1 | happy | P1 | paid order 1,000 / full refund / — | balance +1,000, order *Refunded* | `PAY-41:TC-1` | |
| TC-2 | AC-2 | negative | P1 | refunded order / refund again / — | refused, no money moves | | |
| TC-3 | edge: concurrent refund | edge | P2 | two refunds at once | exactly one succeeds | | |

The rules, because the trace check reads them:
- **Every row names a `TC-n` and the `AC-n` it traces to**, or an edge-case row from section 4.
  A row tracing to nothing tests your assumptions rather than the agreed behaviour. That can
  still be worth doing, but mark it as `edge` so the distinction is visible.
- **Every `AC-n` has at least one `TC-n`.** If one has none, say so. That gap is the useful
  output of writing the plan, more than the filled-in table.
- Types: `happy` · `negative` · `edge` · `boundary` · `security` · `regression`.

## 4. Automate, and tag what you automate

`automate-tests` writes automated tests from the plan using the project's test framework (from
the stack conf: xUnit/NUnit, JUnit, pytest, Jest/Vitest, Playwright, Go test, …). Each test
carries the tag the trace check looks for, anywhere in its name, attribute or comment:

```
PAY-41:AC-2      or      PAY-41:TC-2
```

You can automate before the developer's implementation plan is approved. The plan gate holds back
the developer's code and unit tests until the developer approves the plan. Test code written under
the QA role (`aidlc role qa`) is not part of that plan: it is allowed at any time and in any test
file, so tests written from the acceptance criteria, or a failing test that reproduces a bug, can
come first.

P1 cases must be automated for the Definition of Done. Treat generated tests with the same
suspicion as generated code: **revert the fix and check the test fails.** A test that passes
before and after the change proves nothing.

## 5. The trace check

`trace-check` walks the chain: story `AC-n` → test-plan `TC-n` → tagged test code.

```
[PAY-41] ok   3/3 acceptance criteria traced to test plan and test code
[PAY-42] GAP  no test case traces to: AC-3  (add rows to docs/work/PAY-42/test-plan.md)
[PAY-43] GAP  no test code tagged for: AC-1(TC-1,TC-2)  (tag a test with PAY-43:AC-n or PAY-43:TC-n)
```

It also runs in CI on every PR (`trace_mode: warn` or `enforce`), and inside the developer's
`story-complete`.

## 6. Raising a bug

`raise-bug` writes `<work_dir>/<BUG-ID>/bug.md` with you. **You write it, not the BA and not
the developer.** The developer's agent will not start investigating until section 2 says
something, so this file is what unblocks the fix.

**Section 2 (observed behaviour) is checked against the template.** Fill in:
- **What happens**: what you observed, not what you inferred.
- **Where**: endpoint, screen, tenant, role and environment.
- **Steps to reproduce**: numbered, from a known starting state.
- **Frequency**: always, intermittent, or once.

**Write the symptom, not your theory.** A cause written as the symptom sends the investigation
straight past the real one.

> ✗ "The tenant interceptor is not sending the header on login."
> ✓ "Login succeeds, then every request returns 401 and the user is bounced to sign-in.
>    Safari only, tenant users only, QA environment, every time."

Put your theory in section 5 (investigation log), where it is genuinely useful.

**Section 3 (expected behaviour)** says what should happen **and what says so**: an
acceptance criterion, an ADR or a written requirement. If nothing says what the behaviour
should be, it may be a story rather than a bug; raise that with the BA.

## 7. Verifying a fix

A bug cannot be closed without a **root cause analysis** in section 6. The developer's agent is
blocked from finishing until one exists. Your job is to read it and decide whether it is real.

| Field | What makes it worth reading |
|---|---|
| Root cause | *why* the value was null, not that it was null |
| Why it was not caught | no test? the wrong assertion? only under a second tenant? |
| How long it was live | introduced when, noticed when |
| What stops it recurring | a test that fails without the fix is the minimum |

**Push back on "we will be more careful".** That is not a control, and the defect will come
back. Controls are a test, a type, a constraint, or an invariant that makes the defect
impossible to represent. Then re-run the plan, including the neighbouring edge cases: a fix
that satisfies the reproduction steps and breaks the case next to it is common.

## 8. Read the "not verified" section

Every change ends with an honest list of what was **not** verified: in the feature document, in
the story's Implementation record and in the PR body. It is the most useful paragraph in the
process for deciding where to spend your testing time.

## 9. Sign-off

`qa-signoff` gives a verdict: **PASS** or **FAIL**. It is based on:
- the executed test plan, with a Result in every row
- a clean trace check
- open bugs and their severity
- the "not verified" list

It is written into the story's QA section, and it is item 7 of the Definition of Done. FAIL
names exactly what blocks it. A green pipeline is not a pass.

## Quick reference

| Want to | Do |
|---|---|
| Check criteria are testable | read section 3 and 4; raise with the BA before the sprint |
| Write a test plan | `test-plan <ID>` |
| Automate it | `automate-tests <ID>`; tag tests `<ID>:TC-n` |
| See the gaps | `trace-check <ID>`, or `sh .aidlc/hooks/trace-check.sh --all --tests` |
| Raise a bug | `raise-bug`; section 2 especially |
| Judge a fix | read section 6 of `bug.md`, then re-run the plan |
| Sign off | `qa-signoff <ID>` |
