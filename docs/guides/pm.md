# PM / Scrum Master guide — flow, status, and learning

**Audience: project managers and Scrum Masters.** You own the flow: what goes into a sprint,
whether it is moving, how the team reports, and what the team learns each sprint. You do not
own the technical approach, and you do not need the code checked out.

Workflow names below are agent-neutral. Run them as follows:
- `/sprint-plan` in Claude Code and Cursor
- `/sprint-plan` in Antigravity CLI (`/aidlc:sprint-plan` in legacy Gemini CLI)
- the `sprint-plan` prompt in Copilot
- in Codex or any other agent, say "run the sprint-plan workflow"

---

## 1. One tracker, not two

**Azure DevOps (or your tracker) owns work-item state.** The repository owns the *decisions*:
stories, criteria, ADRs and test plans. Don't keep a second status board in the repo: two
trackers disagree within a sprint, and then people trust neither. The one status that lives in
the repo is the story's **Readiness** (`draft` / `ready`), because it is a property of the
document.

Your workflows read Azure DevOps through `az boards` when `ado_org` and `ado_project` are set in
`aidlc.yaml` (run `az login` once). They also read the story files for readiness, criteria and
the "not verified" lists. Without `az`, they ask you for the sprint's work items.

| ADO state | Meaning in this process |
|---|---|
| New | backlog; the story may still be `draft` |
| Approved / Ready | passed the Definition of Ready |
| Active / Committed | in the sprint, on a branch |
| Resolved | PR merged, awaiting QA sign-off |
| Closed / Done | Definition of Done met, including QA PASS |

## 2. Sprint planning: `sprint-plan`

It proposes a sprint from the ready backlog and checks each candidate against the **Definition
of Ready** ([SDLC-PHASES.md §4](../SDLC-PHASES.md#4-definition-of-ready-and-definition-of-done)):
- criteria written
- edge cases written
- out-of-scope written
- review verdict READY
- QA has read it
- no open blocking decision

Output: `<planning_dir>/sprints/<sprint>.md`. It holds:
- the goal
- the committed stories, with points
- capacity against recent velocity
- risks
- the stories **left out and why**

**Hold the line on ready.** A story that enters a sprint without criteria does not stop work.
The developer's agent drafts criteria and starts anyway, because the gate checks only that
criteria exist. But those criteria were written by someone who wanted to start coding, not by
someone who talked to the business. That is the cost of planning an unready story, and it shows
up at review, not at planning.

## 3. Daily: `standup`

A one-screen summary per person and per story:
- what moved since yesterday (ADO state changes, commits, merged PRs)
- what is blocked, and on what
- what is at risk: no commits for two days, PR waiting for review for over a day, QA FAIL

It is written for the conversation, not instead of it. Read it before standup and talk about
the risks, not the list.

## 4. Status for stakeholders: `status-report`

A report for people outside the team:
- sprint goal and progress
- what shipped (from merged PRs and release notes), in user terms, not ticket numbers
- risks and decisions needed, each with an owner and a date
- quality signals: escaped bugs, open SEV1/SEV2 incidents, trace-check gaps

It states what is **not** known as plainly as what is. "On track" with no evidence is not a
status.

## 5. Sprint review and retrospective: `sprint-review`

At the end of the sprint it produces:
- **Delivered vs committed**: with the reason for every carry-over.
- **Flow metrics**:

| Metric | Where it comes from | Why it matters |
|---|---|---|
| Velocity (points done) | ADO | planning capacity, nothing more |
| Cycle time (Active → Closed) | ADO | how long work actually takes |
| Carry-over rate | ADO | over-commitment or unready stories |
| Stories started without a ready story | `.git/aidlc-audit.log`, story Readiness | is the Definition of Ready real? |
| Escaped defects (bugs found after Done) | ADO bugs linked to closed stories | is the Definition of Done real? |
| Trace gaps at merge | CI trace-check output | are criteria actually tested? |
| Exemptions used (`.aaid-story`) | audit log | is the escape hatch becoming the norm? |

`aidlc metrics [repo] --days 14 --board` gives the git and guardrail side of this table in one
Markdown report: commits naming a work item, AI-co-authored commits, fix share, lead time from
first commit to merge, guardrail events by kind (from the audit log of the clone it runs in),
story readiness and test-plan coverage, and with `--board` the tracker's closed items, merged
PRs and open bugs (under your own sign-in, `aidlc connect`).

- **Retrospective prompts**: what helped, what got in the way, and which gate fired and why.
  It asks rather than answers. The team owns the retro.
- **Actions**: each with an owner and a due date, carried into the next sprint plan. Lessons
  about the codebase go into project memory through `remember`.

Use the metrics to ask questions, not to rank people. A team measured on velocity inflates
points. A team measured on escaped defects writes better criteria, which is the behaviour you
want.

## 6. Where AI changes your job

- **The agent makes starting cheap, so starting too much is the new failure mode.** Watch
  work in progress: five stories at 80% is worse than three done.
- **Review becomes the bottleneck.** Generated code arrives faster than people can read it.
  If PRs wait for review, plan review capacity explicitly rather than asking developers to
  "review faster", which means reviewing less.
- **"Done" means Definition of Done.** That includes QA sign-off and the developer's own written
  review. A merged PR is *Resolved*, not *Done*.

## 7. What you do not own

The technical approach (tech lead), the criteria (BA), the test verdict (QA), the code and its
review (developer), and the release go/no-go (ops). Your workflows report on all of them and
decide none of them.
