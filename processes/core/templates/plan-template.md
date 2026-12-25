# <ID> — Implementation plan

> **Template.** `/plan-change` writes this to `<work_dir>/<ID>/plan.md` before any code is
> written. The developer refines it with the agent in chat, then approves it by typing
> `approve plan`. The agent writes code only after that, and only in the files of section 4.
>
> **The plan gate reads this file.** It needs: a goal (section 1), at least two options, each with
> its Performance and Scalability written (section 2), the chosen approach (section 3), the
> files (section 4) and the tests (section 5). Lines still in `<placeholder>` form count as empty.
>
> **Any change after approval withdraws it.** The approval is of this text: change a file in
> section 4 or the approach, and the person approves again. Section 7 is written by the approval,
> never by the agent or by hand.

| | |
|---|---|
| **Work item** | <ID> — <story.md or bug.md> |
| **Covers** | <AC-1, AC-2, ... or the bug's symptom> |

## 1. Goal and scope

<What the change must achieve, in behaviour, and which acceptance criteria it covers. The
constraints it works within: performance budget, compatibility, data volume, deadlines.
What it deliberately does not do.>

## 2. Options considered

<At least two genuinely different approaches. Not a straw man next to the favourite: an option
you would defend. For each, be concrete - "O(n) per request over all orders" beats "may be slow".>

### Option A — <name>

- **How it works**: <the shape of the solution: components, data flow, where it lives>
- **Performance**: <cost per call: time and space complexity, queries, I/O, allocations on the hot path>
- **Scalability**: <what happens at 10x the data, the users, the concurrency; horizontal scaling; limits>
- **Maintainability**: <fits the existing patterns? new dependencies? how much code, how testable>
- **Fit with this project**: <the layer/module it belongs in, the ADRs and helpers it follows or reuses>
- **Risk**: <what can go wrong, what it touches that others depend on>

### Option B — <name>

- **How it works**: <...>
- **Performance**: <...>
- **Scalability**: <...>
- **Maintainability**: <...>
- **Fit with this project**: <...>
- **Risk**: <...>

## 3. Chosen approach and why

<Which option, and why it beats the others for THIS change: the trade-off accepted and what it
buys. The design decisions that follow from it: where the code lives (layer, module), what it
reuses, data structures and indexes, caching, async or not, error handling and logging, public
contracts and their compatibility. A decision that outlives this change belongs in an ADR
(/write-adr).>

## 4. Files to change

<Every file to create, change or delete - tests included. The agent may not touch a file that is
not listed here; a folder (ending in /) or a glob covers what is inside it.>

- `<path/to/file.ext>` — <create | change | delete>: <what changes, in a few words>

## 5. Tests

<How each acceptance criterion (or the bug) is proven: the test, where it lives, what it asserts.
Tests are tagged <ID>:AC-n so the trace check finds them.>

- AC-1 → `<path/to/test>`: <what it proves>

## 6. Risks, rollback and what is not covered

<Migrations, feature flags, backward compatibility, how to undo it. What this plan does not
verify and why.>

## 7. Approval

<Written when the person types "approve plan" in the agent's chat. Do not fill in.>

- **Plan approved by**:
- **Plan fingerprint**:
