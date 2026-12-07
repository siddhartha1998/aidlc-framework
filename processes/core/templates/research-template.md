# <RES-ID> — <the question, as a question>

| | |
|---|---|
| **Research** | `<RES-ID>` |
| **Timebox** | how long before we stop and decide with what we have |
| **Component** | service or module, or none |
| **Tracker item** | Azure DevOps / Jira / GitHub id |
| **Raised by** | |
| **Date** | |

---

## 1. Why this is being asked now

> What decision is waiting on the answer. If nothing is waiting on it, this is reading, not
> research, and it does not need a work item.

## 2. The question

> **This section is the gate.** The agent will not start until it says something.

**What we are trying to learn:**

**What would count as an answer:**

> Be concrete. "Understand the options" is not an answer anyone can recognise arriving.
> "Whether a tenant can be moved between databases without downtime, and roughly what it
> costs" is.

**What we will do differently depending on the answer:**

> If every answer leads to the same action, the research is not needed.

## 3. Timebox and what happens when it runs out

> Spikes expand to fill whatever time they are given. Say the limit, and say what gets decided
> on the evidence available if the limit is reached — "we go with the simpler option" is a
> legitimate default.

## 4. What was tried

> Kept as you go, dead ends included. The next person investigating something adjacent learns
> more from what you ruled out than from the conclusion.

| Approach | What happened | Verdict |
|---|---|---|
| | | |

---

## 5. Findings

> **Required before this can be closed.** Written at the end, not predicted at the start.

### The answer

> Directly answer the question in section 2. If the answer is *we still do not know*, say that
> — a spike that ends undecided is a result, and an honest one is worth more than a confident
> guess that gets built on.

### What it costs

> Effort, risk, operational burden, what it forecloses. The option that is cheapest to build is
> often not the one that is cheapest to live with.

### What was ruled out, and why

> This is the part that stops the same question being asked again in six months.

### Recommendation

> What you would do, and your confidence in it. Name the thing that would change your mind.

## 6. What happens to the code

> Spike code is thrown away by default — say so explicitly here, and delete it.
>
> If any of it is to be kept, it needs a Story or a Task of its own with real acceptance
> criteria. Code written under a spike had none by design, so it has never been specified and
> nobody has agreed what correct means. Promoting it quietly is how unreviewed code becomes
> load-bearing.

- [ ] Spike branch deleted
- [ ] Follow-up story raised, if anything is to be kept: `<ID>`

## 7. What was NOT investigated

> The boundaries of what you looked at. Scale you did not test, configurations you did not
> try, the provider you did not have credentials for.
