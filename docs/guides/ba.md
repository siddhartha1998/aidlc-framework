# BA guide — writing the work the agents build from

**Audience: BAs and product owners.** You own the *what* and the *why*: requirements, stories
and acceptance criteria.

Your output is the contract that developers and AI agents build against. When it is precise,
the agent builds the right thing and the review has something to check against. When it is
vague, the agent produces something plausible and nobody can say afterwards whether it was
correct.

Workflow names below are agent-neutral. Run them as follows:
- `/write-story` in Claude Code and Cursor
- `/write-story` in Antigravity CLI (`/aidlc:write-story` in legacy Gemini CLI)
- the `write-story` prompt in Copilot
- in Codex or any other agent, say "run the write-story workflow"

You don't need the service code checked out. In a multi-repo product you work in the planning
repository only.

---

## 1. What you own

| Artifact | Where (defaults; `aidlc.yaml` may move them) | Workflow |
|---|---|---|
| Requirement sources: your brief and attachments as `SRC-n` | `docs/planning/sources/` | `import-sources` |
| Business requirements (BRD) with `BO-n` objectives and `BR-n` needs | `docs/planning/brd.md` | `write-brd` |
| Product requirements (PRD) with `FR-n` / `NFR-n`, each tracing to a `BR-n` | `docs/planning/prd.md` | `write-prd` |
| Backlog: epics broken into stories | Azure DevOps + `docs/work/<ID>/story.md` | `refine-backlog` |
| **The contract**: one story per story, task or sub-task | `docs/work/<ID>/story.md` | `write-story` |
| Review of your own artifacts before anyone builds | `<artifact>/review.md` | `review-artifact` |
| Baseline requirements for an existing system | `docs/planning/prd.md` | `requirements-from-code` |

You do **not** own assignees, hours, status or blocked reasons; those live in Azure DevOps.
Nor do you start stories; developers do. Nor the *how*; that belongs to the tech lead and the
developer.

## 2. Choosing the work-item type

This decides which rules the developer's agent works under, so get it right at intake.

| Type | Use when | What you must write |
|---|---|---|
| **Epic** | a theme spanning several stories | nothing; it is a container. Run `refine-backlog` to write its children. |
| **Story** | new or changed behaviour a user can observe | `story.md` with acceptance criteria |
| **Task** | work with no user-visible behaviour | `story.md` with acceptance criteria |
| **Sub-Task** | a slice of a story that ships separately | `story.md` with acceptance criteria |
| **Bug** | built behaviour is wrong | `bug.md`, usually raised by QA |
| **Improvement** | restructuring, behaviour unchanged | nothing |
| **Research** | a question that must be settled before committing to a design | `research.md` with the question, what counts as an answer, and which decision waits on it |

**Bug or story?** A bug means built behaviour is wrong against something written down. A story
means the behaviour is right but insufficient. That distinction changes the rules the
developer works under, and it is often got wrong at intake. That call is yours.

## 3. Writing a story

`write-story` drafts `docs/work/<ID>/story.md` from `docs/templates/story-template.md` and asks
the questions that matter: who for, what changes, what the edge cases are.

### The parts that are machine-read

The gates and the trace check parse your file. Get these exactly right, or a developer is
blocked by a message that will look wrong to them:

| Thing | Must be |
|---|---|
| The heading | `## 3. Acceptance criteria`, with `## 4.` appearing later |
| Each criterion | `- **AC-1**: **Given** … **When** … **Then** …` |
| Requirement link | the `Requirement` row names a `BR-n` from the PRD (or why there is none) |
| Readiness | `draft` until `review-artifact` says READY, then `ready` |

**A copied template is rejected.** If the criteria are still `<state>` / `<action>` /
`<observable outcome>`, the story counts as unwritten. That is deliberate: an invented
criterion is worse than a missing one, because it looks settled.

### What makes a criterion worth writing

Observable, and checkable by someone who did not build it. "Works correctly" is not a
criterion, and neither is "returns the right data" (right according to what?).

> - **AC-1**: **Given** a paid order of 1,000 NPR, **When** a full refund is issued,
>   **Then** the customer's balance increases by 1,000 NPR and the order shows *Refunded*.
> - **AC-2**: **Given** an order already refunded, **When** a refund is requested again,
>   **Then** it is refused with "already refunded" and no money moves.

A P1 story needs at least `p1_min_acs` criteria (default 3). If you cannot write three, the
story is either too small to exist or not understood well enough to start.

### Section 4 is not optional

The edge-case table is where most defects are prevented. It lists the states where the obvious
implementation is wrong: the empty list, the second tenant, the concurrent request, the upstream
timeout, the limit reached. The developer's agent must check its work against it before it can
finish. If you can't think of any edge cases, the story isn't understood yet; it doesn't mean
it has none.

### Out of scope is not optional either

Write down what a reasonable person would assume is included and isn't. A story with an empty
"out of scope" list has usually not been thought about hard enough.

## 4. Before a story enters a sprint: Definition of Ready

Run `review-artifact` on the story. It reads it through four lenses (Skeptic, Builder, Breaker,
Tester) and gives a verdict:
- **READY**: set Readiness to `ready`.
- **READY_WITH_FIXES**: fix each finding, then set `ready`.
- **NOT_READY**: the findings say why. Usually a criterion nobody can test, or a missing decision.

The full checklist is in [SDLC-PHASES.md §4](../SDLC-PHASES.md#4-definition-of-ready-and-definition-of-done).
Ask QA to read the criteria too: a criterion QA cannot test is one a developer cannot build
correctly either.

## 5. Your real leverage: criteria before the code exists

The whole mechanism rests on one fact: criteria written *before* the code can still change it.
Written afterwards, they describe whatever got built, which is documentation, not specification.

The system will not wait for you. If a developer is blocked and you have not reached their
story, they write it themselves and start. That is deliberate: a gate only you could open would
make you a queue, and a queued developer works around the process entirely. So the question is
not *whether* a story gets written. It is whether it is written by someone who has talked to
the business, or by someone who wanted to start coding ten minutes ago. That part only you can
do.

## 6. Requirements and the backlog

- **Start from what you have.** Give your agent a typed brief and/or attach the documents (Word,
  Excel, PowerPoint, PDF, e-mails, meeting transcripts, photos). `import-sources` turns each into a
  numbered source `SRC-n` with its text, so every requirement can cite where it came from.
- `write-brd` drafts the BRD **from those sources**: objectives (`BO-n`), stakeholders, scope,
  business requirements (`BR-n`), rules, constraints, risks. It drafts first and then asks you
  only the questions that block a Must requirement, and it never invents a requirement: a gap
  becomes an open question.
- `write-prd` turns each `BR-n` into product requirements (`FR-n`, `NFR-n`), each tracing to the
  `BR-n` it serves. Every story then names an `FR-n`, which is how a business need is later shown
  to be built and tested.
- `trace-check --plan` (run by both, and by `review-artifact`) proves it mechanically: every
  `BR-n` covered by an `FR-n`, every requirement sourced, every Must `FR-n` in the backlog.
- `refine-backlog` breaks an epic into stories, splits anything too big to finish in a sprint,
  proposes points and priority, and flags stories that fail the Definition of Ready.
- `sync-board` puts the ready stories on the team's board (Azure Boards, GitHub or GitLab
  Issues), with their acceptance criteria and their `FR-n` / `BR-n` as tags, links each to its
  epic, and writes the work-item id back into the story. Run it again at any time: `sync-board
  check` lists where the board and the files disagree. It runs under your own account, so run
  `aidlc connect` once on your PC first.
- On an existing system, `requirements-from-code` reverse-engineers a baseline from the code.
  Correct it; don't trust it. Its value is giving new stories something to trace to.

## 7. When a developer says the gate is wrong

Nine times out of ten the story is fine and the branch name is the problem. Ask for the exact
message:

| They see | Cause |
|---|---|
| `names no work item` | branch name: nothing for you to fix |
| `no description for <ID>` | the file is not at `<work_dir>/<ID>/story.md`, or the ID differs |
| `has no acceptance criteria` | the story was copied, not written |
| `this is an EPIC branch` | they branched from an epic; the children need writing |

## 8. What the agent will do for you, and what it will not

Ask it to draft. It is good at turning a described behaviour into Given/When/Then, and at
proposing edge cases you have not considered. It is not good at knowing which of those the
business actually wants. Read what it writes before it reaches a developer, and **delete the
criteria that are merely plausible**.
