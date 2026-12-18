# <STORY-ID> — <Title>

> **Template.** Copy to `<work_dir>/<STORY-ID>/story.md` (see `aidlc.yaml`) and fill it in.
> `/write-story` produces this shape for you; this file is the reference for what "complete
> enough to build" means.
>
> **The agent may not write code for this story until this file exists and section 3 is filled
> in.** That is enforced by the story gate. It binds the agent, not you — but it exists because
> criteria written *before* the code can still change it.

| | |
|---|---|
| **Story** | `<STORY-ID>` |
| **Epic** | `<epic id>` — `<epic title>` |
| **Requirement** | `FR-n` from the PRD (which traces to a `BR-n` in the BRD), or why there is none (tech debt / compliance / bug follow-up) |
| **Points** | `<1 / 2 / 3 / 5 / 8>` |
| **Priority** | `<P1 / P2 / P3>` |
| **Component** | service, module or screen this changes |
| **Tracker item** | `<Azure DevOps / Jira / GitHub id>` *(blank until created)* |
| **Readiness** | `draft` — becomes `ready` only on a `/review-artifact` verdict of READY |
| **Written by** | `<name>` |
| **Date** | `<YYYY-MM-DD>` |

---

## 1. The ask

As a **<persona>**, I want **<capability>**, so that **<the outcome they actually get>**.

*One paragraph of context: what is true today, and why that is a problem. A developer who has
never touched this area should understand the "why" without opening the code.*

## 2. Scope

**In scope**
- <what this story changes>

**Explicitly out of scope**
- <what a reasonable person might assume is included, and is not>

*A story with no "out of scope" list has usually not been thought about hard enough.*

## 3. Acceptance criteria

*Numbered, Given/When/Then, observable. Each one must be checkable by someone who did not write
the code. "Works correctly" is not an acceptance criterion.*

- **AC-1**: **Given** <state>, **When** <action>, **Then** <observable outcome>.
- **AC-2**: **Given** <state>, **When** <action>, **Then** <observable outcome>.
- **AC-3**: **Given** <state>, **When** <action>, **Then** <observable outcome>.

> **P1 stories need at least `p1_min_acs` (default 3).** If you cannot write that many, the
> story is either too small to be its own story or not understood well enough to start.
> The ids are permanent: tests are tagged `<STORY-ID>:AC-n`, so never renumber — strike a
> criterion through and add a new id instead.

## 4. Edge cases and failure behaviour

*The half that gets skipped and then becomes a production incident. For each: what happens, and
what the user sees. If a row does not apply, say why rather than deleting it.*

| Situation | Expected behaviour |
|---|---|
| <empty / missing data> | |
| <permission denied> | |
| <concurrent change by another user> | |
| <upstream or network failure> | |
| <limit reached> | |

## 5. Dependencies

- **Blocked by**: `<ID>` or *None*
- **Blocks**: `<ID>` or *None*
- **Needs a decision first**: `<open question>` or *None*

## 6. Notes for the developer

*Anything that saves them an hour: a relevant ADR, an invariant that is not obvious, a file worth
reading first, a trap already recorded in the project memory.*

*If stories live in a separate planning repository, reference code as **plain paths**, never
links — BA and QA may not have the code checked out.*

## 7. Definition of Done

Beyond the standard Definition of Done in `docs/SDLC-PHASES.md` of the framework:

- [ ] Every AC above has a test that fails without the change, tagged `<STORY-ID>:AC-n`
- [ ] <anything additional this story specifically needs>

---

## QA — test plan

The plan lives in its own file, not here: **`<work_dir>/<STORY-ID>/test-plan.md`**, written by
`/test-plan <STORY-ID>`. Every test case traces to an `AC-n` from section 3 or to a row in
section 4. A second copy inside this file would be the one that goes stale.

---

## Implementation record

*Filled in by the developer as they go. This is what makes the story reviewable by someone who
was not there.*

- **Branch**: `<branch>`
- **PR**: `<url or id>`
- **What changed**: <one or two sentences, in behaviour>
- **Acceptance criteria status**: <AC-1 met — where; AC-2 met — where; …>
- **What was NOT verified**: <be specific — "builds clean" is not "works">
- **Decisions taken**: <anything a reviewer would otherwise have to ask about>
- **Developer review**: <what YOU checked in the diff, what you deleted, what you changed your
  mind about. Not the agent's self-review — yours. `/create-pr` will not open a PR (and CI will not pass it) until this
  says something, and the agent must never fill it in.>
- **Reviewed by**: <your name>  <date>
