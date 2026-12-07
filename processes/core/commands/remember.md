---
description: Add a dated, sourced entry to the project memory — a decision, a gotcha, a convention or a domain fact — without rewriting what is there.
role: all
phase: 8
argument-hint: "[the thing to remember]"
---

Record something this project learned so that the next person — and the next agent session —
does not have to learn it again. The memory file is read by every AI agent working here, which
makes it powerful and also expensive: every line competes for attention with every other line.
Add only what earns its place.

---

## Step 1 — Find the memory file

Read `aidlc.yaml` for `memory_file` (default `docs/memory.md`). If the file does not exist,
create it from `<templates_dir>/memory-template.md` and say that you did.

## Step 2 — Decide whether it belongs here at all

Ask yourself, and say the answer:

| If it is … | It belongs in … | Not here because … |
|---|---|---|
| a trap someone already fell into, not visible in the code | **memory — Gotchas & Bugs** | — |
| a choice that constrains future work, small | **memory — Decisions** | — |
| a choice that is hard to reverse or crosses services | an ADR (`/write-adr`) | memory is a one-liner; an ADR carries the options and consequences |
| how things are done here, differing from the obvious | **memory — Patterns & Conventions** | — |
| a business fact newcomers get wrong | **memory — Domain** | — |
| an invariant of one function or class | a comment in that code | it should be read where it applies |
| a task, a to-do, a status | the tracker | memory is not a backlog |
| something already in `AGENTS.md`, an ADR or a feature doc | nowhere new | duplicates drift apart |

If it does not belong, say where it does belong and stop — offer to put it there instead.

## Step 3 — Write the entry

One entry, in this exact shape, under the right section heading:

```
- [YYYY-MM-DD] <the fact, in one or two lines>. Why: <what goes wrong if you don't know it>. (<source: story / bug / incident / PR id>)
```

Rules:
- **Today's date**, in ISO form.
- **The fact, not the story of how it was found.** "`AddToRole` adds a role; it does not
  replace one — this product allows exactly one" beats a paragraph of debugging history.
- **A Why**. An entry without consequences gets skimmed and ignored.
- **A source** — the id that lets someone find the detail. If there is none, write `(conversation)`.
- **No secrets, credentials, customer data or personal data**, ever. Memory is read by agents
  and often by external services.

## Step 4 — Append, never rewrite

Add the entry at the **end** of its section. Do not reorder, reword, merge or delete existing
entries — even ones that look stale. If the new entry contradicts an old one, add the new one
and end it with `Supersedes the [YYYY-MM-DD] entry on <topic>.` A person curates the file
quarterly; an agent never does.

## Step 5 — Confirm

Show the entry exactly as written and the section it went into.

```
Next: carry on - recorded under <section> in <memory_file>
```
