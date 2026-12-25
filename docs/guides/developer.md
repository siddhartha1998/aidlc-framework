# Developer guide — building with an AI agent inside the gates

**Audience: developers.** You own the code, its tests, its feature document, and the PR you
sign.

One thing first: **none of this binds your hands.** Open a file, type a change, commit it, and
no process hook asks you for anything. Only the code and security standards apply to you, at
commit and at the PR. The process rules bind the **AI agent**, because generated code is the
case where nobody has thought the problem through yet and the output looks finished either way.

Workflow names below are agent-neutral. Run them as follows:
- `/start-work` in Claude Code and Cursor
- `/start-work` in Antigravity CLI (`/aidlc:start-work` in legacy Gemini CLI)
- the `start-work` prompt in Copilot
- in Codex or any other agent, say "run the start-work workflow"

---

## 1. Setup, once per clone

```sh
git config core.hooksPath .githooks          # pre-commit + commit-msg (fixed point 3)
sh <path-to>/aidlc/bin/aidlc doctor .  # 0 failing = you are set up
```

The agent hooks need no setup; they load from the agent's config in the repository. Codex users
trust the project and review the hooks once (`/hooks`), Antigravity users trust the folder if `agy`
asks, and Gemini users approve the project
hooks when asked. On Windows you need Git for Windows; `doctor` tells you if `sh` cannot be found.

## 2. The work-item type decides the rules

The branch carries the type: `<prefix>/<ID>-<slug>`, for example `feature/12345-refund-api`. Every
gate reads it.

| Type | Branch | Before the agent writes code | After |
|---|---|---|---|
| **Epic** | `epic/` | no code at all: break it into stories | — |
| **Story / Task / Sub-Task** | `feature/` `task/` `subtask/` | `story.md` with `AC-n` criteria | feature-doc change-log |
| **Bug** | `bugfix/` `fix/` `hotfix/` | `bug.md` with the observed behaviour | **RCA** + feature doc |
| **Improvement** | `refactor/` `chore/` `perf/` | nothing | existing feature doc brought up to date |
| **Research** | `spike/` | `research.md` with the question | **findings**, no feature doc |

Why each rule exists:
- **An epic writes no code** because its criteria live in its children. Code against the epic
  itself has none.
- **A bug is asked for the symptom, not criteria.** Nobody can write criteria for behaviour
  they have not diagnosed. What it owes afterwards is the root cause.
- **An improvement is asked for nothing** because behaviour should not change. If you find
  yourself changing behaviour, stop: it is a story or a bug.
- **Research owes findings**, plus an explicit decision about whether any spike code is kept.
  If it is kept, that needs its own story.
- **An unrecognised prefix gets the strictest rule** (Story). A typo must not be a way out.

## 3. The loop

| Step | Workflow | What it does |
|---|---|---|
| Start | `start-work` | picks the type, builds the branch name, branches from the **remote default**, makes sure the description exists (drafting it with you if not) |
| **Plan** | `plan-change` | weighs at least two approaches (performance, scalability, maintainability), picks one, lists the files and tests in `<ID>/plan.md`. You refine it in chat and approve it by typing `approve plan`; with `plan_gate` on, no code or unit tests before that, and only in the files it lists |
| Build | `implement` | builds against every `AC-n`, writes tests tagged `<ID>:AC-n`, runs `build_cmd` / `test_cmd` |
| Stuck on a bug | `debug` | reproduce → hypothesis → evidence → root cause, written into `bug.md` |
| **Account for it** | `explain-change` | the agent walks you through its own diff, lists what it added that **no criterion required**, ranks the three places most likely to be wrong, then **stops** |
| **Your review** | — | §4. The one step nobody can do for you. |
| Document | `document-change` | review → fix → feature-doc change-log, in that order |
| Close out | `story-complete` | every AC and edge case met/not met, tests, standards, trace check, reviewer agents, Implementation record |
| PR | `create-pr` | pushes, links the work item, builds the body from the story, refuses without your review |
| Design | `write-adr`, `threat-model` | when the change makes a decision someone will later ask "why" about |

**The order is review → fix → document, always.** A document written before the review
describes code that is about to change, and nobody goes back to fix it.

## 4. Your review — the step nobody can do for you

Everything the hooks enforce has the agent checking the agent. That is useful, but it is not
review. You sign the PR, and "the AI wrote it" has never answered "why is this line here".

**First, run `explain-change`.** Then read the diff yourself (`git diff`, not the summary) and
check five things, in the order they usually go wrong:
1. **Is this code needed at all?** The most common defect in generated code is not that it is
   wrong but that it is *surplus*: interfaces with one implementation, null guards for
   impossible states, `catch` blocks that swallow, config flags nobody asked for, helpers used
   once. **If no acceptance criterion needs it, delete it.**
2. **Can you explain each change without the agent?** Pick any non-trivial line and say why it
   is there. Code you cannot explain is code you cannot debug at 2am.
3. **Does it do what the criteria actually say?** Go AC by AC, then through the edge-case table
   (section 4 of the story). That table is where plausible code is usually wrong.
4. **Did it call things that exist, and copy patterns that apply?** Watch for an invented
   overload that happens to compile, and for a pattern lifted from a feature with different
   rules (tenancy especially).
5. **Did it change more than the story asked for?** Run `git diff --stat` and ask why each file
   is there.

Then check the change against **project memory** (`memory_file`, usually `docs/memory.md`),
specifically the *Gotchas* section. Those are defects this project has already paid for once,
and an agent reproduces every one of them unless something stops it.

**Mutation-check the important tests.** Revert the fix, confirm the test fails, then restore
it. AI-written tests fail this more often than hand-written ones.

Then record it in the story's Implementation record:

```
- **Developer review**: read the full diff. Deleted IRefundPolicy (one implementation, AC-2
  needs only the amount). Checked idempotency against the double-refund trap in memory.md.
  Did not verify the partial-refund path on the legacy gateway.
- **Reviewed by**: <name>  <date>
```

`create-pr` will not open the PR until that field says something. It is deliberately a
sentence, not a checkbox: cheap to write if you read the code, awkward if you did not.

## 5. What the agent cannot do

- Write source on an epic branch, against a missing description, or against criteria that are
  still template placeholders.
- Write source before you approve its implementation plan (`plan_gate`), or touch a file the
  approved plan does not list. It cannot approve the plan for you: the approval comes only from
  you typing `approve plan`, and any change to the plan withdraws it.
- End a turn with a feature's code newer than its feature document.
- End a turn with the edited files failing the code or security standard. It gets one attempt
  to fix them, and is then told to hand over to you.
- Edit its own guardrails: `.aidlc/`, `aidlc.yaml`, agent hook configs, `.githooks/`, CI files
  or `CODEOWNERS`.
- Run destructive commands (`rm -rf` on tracked trees, force push, `reset --hard`, history
  rewrite, DB drop, `--no-verify`). It must ask before push, migrations, cloud CLIs and
  outbound calls. Agents that cannot ask refuse instead.
- Read `.env`, private keys or secret files.

## 6. Committing

```sh
git commit -m "feat(refunds): restore the balance on the original card (#12345)"
```

- **commit-msg** checks Conventional Commits (`<type>(<scope>): <subject> (#<ID>)`) and, for the
  types in `commit_require_id` (`feat` and `fix` by default), that the work-item ID is present.
  See `docs/standards/GIT-STANDARD.md`.
- **pre-commit** also checks the branch name against `branch_prefixes`. A misnamed branch is
  renamed with `git branch -m <new-name>`.
- **pre-commit** runs the code standard (your stacks' formatters and linters, staged files
  only) and the security standard. It refuses a staged file with unstaged edits, because the
  check would read one version while git commits another.
- Nothing about stories or documents runs at commit. Git cannot tell your keystrokes from the
  agent's.

## 7. When something blocks you

| Message | Cause | Fix |
|---|---|---|
| `this branch names no work item` | branch name | `start-work`, or put the ID on line 1 of `.aaid-story` |
| `no description for <ID>` | nobody wrote it | write it, or let the agent draft it with you and read it |
| `has no acceptance criteria` | template copied, not written | replace the `<state>` placeholders with real criteria |
| `Blocked by the plan gate: ... no implementation plan` | `plan_gate` is on and `<ID>/plan.md` does not exist | ask the agent for `plan-change`, read the plan, refine it, then type `approve plan` |
| `Blocked by the plan gate: ... not approved yet` / `changed after it was approved` | the plan is a draft, or it changed since you approved it | read it (or what changed), then type `approve plan` |
| `... is not in the approved plan` | the agent wants to touch a file section 4 does not list | let it add the file to the plan with the reason, read it, then `approve plan` again |
| `Blocked by the ready gate` | `ready_gate: on` and the story is not reviewed READY | run `review-artifact` on the story; fix its BLOCKER / MAJOR findings |
| CI: `design-check: … no ADR or threat model` | the PR touches `high_risk_paths` | ask the architect; name the ADR in the story or a commit (`ADR-0007`), or add the threat model |
| CI: `coverage … below the floor` | new code without tests | add tests for the uncovered lines (the report lists them); never lower `coverage_min` in the PR |
| CI: `ai-review: … BLOCKER` | the AI reviewer found a blocker | fix it, or a reviewer writes in the PR why the finding is wrong |
| any other red pipeline | build, test, environment | run `fix-build`: it reads the failed run's logs and classifies the failure |
| `this is an EPIC branch` | branched from an epic | break it down and start a child |
| `bug <ID> has no symptom described` | `bug.md` section 2 empty | QA writes what happens, where, and how to reproduce it |
| `its document is older than the code` | stop gate | review, fix, then `document-change` |
| `[guard] BLOCKED: …` | destructive command | run it yourself if you mean it: you can see what it touches |
| pre-commit: `UNSTAGED changes` | partial staging | `git add` the files |
| pre-commit: `[BLOCK] secret …` | a secret in a staged file | move it to the secret store, and **rotate it** if it was ever pushed |

### Escape hatches, and what they cost

For a hotfix, a build break or a spike, **you** (never the agent) write the reason and an
expiry in `.aaid-story`:

```
hotfix: prod incident INC-4471
expires: 2026-12-06
```

This stands down every process gate until that date. Delete the file when you are done.
`git commit --no-verify` skips pre-commit, **including the security scan**. CI will still catch
it, later and more publicly, so fix the finding instead.

## 8. The one habit that matters

Write down **why**, in the code: invariants the type system cannot express, why the obvious
approach was rejected, consequences that live in another file. That is what makes AI
assistance useful here rather than dangerous. A comment saying *"one role per user — Add
appends, so remove first"* is read by every future agent session; the same knowledge in your
head is read by none of them. When a lesson is bigger than one line, use `remember` to put it
in project memory.
