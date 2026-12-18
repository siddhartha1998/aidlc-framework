# <BUG-ID> — <one line: the symptom, not the suspected cause>

| | |
|---|---|
| **Bug** | `<BUG-ID>` |
| **Severity** | Critical / High / Medium / Low |
| **Component** | service, module or screen |
| **Found in** | environment and version |
| **Tracker item** | Azure DevOps / Jira / GitHub id |
| **Raised by** | |
| **Date raised** | |

---

## 1. Summary

> One or two sentences a reader can act on. What is broken, for whom.

## 2. Observed behaviour

> **This section is the gate.** The agent will not start investigating until it says
> something. Write what actually happens — not what you think causes it. A cause written
> here as if it were a symptom sends the investigation straight past the real one.

**What happens:**

**Where:** which endpoint, screen, environment, tenant or user role.

**Steps to reproduce:**

1.
2.
3.

**Frequency:** always / intermittent / once.

## 3. Expected behaviour

> What should happen instead, and what says so — an acceptance criterion from a story, an
> ADR, a written requirement. "It should not error" is a start, not an answer.

## 4. Impact

> Who is affected and how badly. Data loss, security exposure, tenants blocked, cosmetic.
> This is what decides whether the fix ships now or in the next sprint.

## 5. Investigation log

> Filled in as you go. Keep the dead ends — the next person investigating something similar
> learns more from what you ruled out than from the answer.

| What was checked | Result |
|---|---|
| | |

---

## 6. Root cause analysis

> **Required before the bug can be closed.** Written after the fix, not before.

### What the root cause actually was

> The defect itself, in one paragraph. Not "a null reference" — *why* the value was null,
> and why nothing prevented it.

### Why it was not caught

> The honest part. No test covered it? The test covered it but asserted the wrong thing?
> It only appears under a second tenant? A code review looked at it and did not see it?

### How long it was live

> When it was introduced, when it was noticed, and how the gap was closed.

### What stops it recurring

> A test that fails without the fix is the minimum. A type, a constraint or an invariant
> that makes the defect unrepresentable is better. "We will be more careful" is not a
> control and should not be written here.

| Prevention | Where | Done |
|---|---|---|
| | | [ ] |

## 7. The fix

- **What changed**: in behaviour, not file names.
- **Tested**: what you ran, and what it proved. A test that passes before *and* after the
  fix is not covering this bug — revert the fix and confirm the test fails.
- **Blast radius**: what else touches this code path.
- **Developer review**: <what YOU checked in the diff. Not the agent's self-review — yours. CI
  will not pass the pull request until this says something, and the agent must never fill it in.>
- **Reviewed by**: <your name>  <date>

## 8. What was NOT verified

> State it plainly. Which environments, which tenants, which paths you did not exercise.
> "Builds clean" is not "works".
