---
description: Record an architecture decision as a numbered ADR — context, real options including doing nothing, the decision, its consequences and the signal that would reopen it.
role: arch
next: review-artifact write-design
phase: 2
argument-hint: "[decision title]"
---

Write down a decision that is expensive to reverse, so that the next person — or the next agent —
does not reverse it by accident. An ADR is the answer to "why on earth is it done this way?",
written while the people who know are still here.

**The decision is a person's; the agent records it.** Do not pick the option yourself. If the
person has not decided, write the ADR with status `Proposed` and the options laid out fairly.

---

## Step 1 — Is this an ADR?

Worth an ADR: a choice that is hard to reverse, crosses services or teams, constrains future
work, or that someone will reasonably question later — data store, tenancy model, auth scheme,
integration pattern, a public API contract, a framework, a security control.

Not worth one: a local implementation detail (a code comment), a small convention (`/remember`),
a task (the tracker). Say so and stop if it does not qualify.

## Step 2 — Settings and numbering

Read `aidlc.yaml` for `adr_dir` (default `docs/adr`) and `templates_dir`. List existing ADRs: the
new number is the highest existing plus one, zero-padded to four digits. File name:
`<adr_dir>/<NNNN>-<slug>.md`. Read related ADRs — this one may supersede one.

## Step 3 — Gather the substance

Ask, and play back:

1. **Context** — what forces this decision now? The requirement (`FR-n` / `BR-n`), constraint, incident
   or scale threshold. Facts, not advocacy.
2. **Options** — at least two real ones, plus **do nothing**. For each: what it is for and against.
   If the person has only one option in mind, ask what the obvious alternative would be and why
   not — an ADR with one option is a press release.
3. **Decision** — which option, stated "We will …". Or `Proposed` if not yet decided.
4. **Consequences** — what becomes easier, what becomes harder or forbidden, and the **invariants
   the code must now respect**. The last is what future changes break.
5. **Reopen signal** — what would tell us it was wrong.

## Step 4 — Brownfield: decisions already made

For an existing system, record the decisions that are already in the code. Set **Recorded** to
`retrospectively — the decision predates this record`, status `Accepted`, and be honest in the
Context about what is known and what is reconstructed ("the reasons were not recorded; the likely
drivers were …"). That honesty is more useful than a confident fiction.

## Step 5 — Write it

Write the file from `<templates_dir>/adr-template.md`. If it supersedes an older ADR, set the old
one's status to `Superseded by ADR-<NNNN>` — the only edit ever made to an accepted ADR.

If the decision creates an invariant that agents must know, propose a one-line addition to the
non-negotiable rules in `AGENTS.md` (a person makes that edit — the file guides every agent).

## Step 6 — Hand over

```
Next: /review-artifact <adr path> - then the deciders mark it Accepted
```
