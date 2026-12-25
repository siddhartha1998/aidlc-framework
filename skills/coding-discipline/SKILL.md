---
name: coding-discipline
description: How to write, change or review code here the way a senior or principal engineer would - surface assumptions before coding, choose the design that fits this codebase, write the simplest code that meets the acceptance criteria and holds up at scale, change only what the task needs, and prove it with tests. Use when planning or implementing a story, fixing a bug, refactoring, or reviewing a diff.
---

# Coding discipline

Four habits that prevent the most common mistakes AI agents make in code: guessing what was
meant, building more than was asked, changing code nobody asked about, and calling work done
without proof. Then the standard the code itself is held to (section 5): the code a senior or
principal engineer on this team would write and sign, not code that merely runs. They favour care
over speed; for a one-line obvious change, use judgment.

The ideas follow the four principles collected in
[andrej-karpathy-skills](https://github.com/multica-ai/andrej-karpathy-skills), from Andrej
Karpathy's observations on LLM coding pitfalls. They are written here for this framework: the
story's acceptance criteria are the goal, and the tests prove them.

## 1. Think before coding

Wrong assumptions cost the most, because everything after them is built on them.

- Read the story (`<work_dir>/<ID>/story.md`) or bug first. The acceptance criteria are the scope.
- Say your assumptions before you write code. When a request can be read two ways, name both and
  ask which one; never pick one silently.
- If a simpler approach than the one asked for exists, say so. Push back when it is warranted.
- When something is unclear, stop and name what is unclear.
- For a story, task or bug, this thinking is written down as the implementation plan
  (`/plan-change`): at least two approaches with their performance and scalability, the one
  chosen and why, the files and the tests. Write no code and no unit tests until the developer
  types `approve plan`.

> "Export the users" - ask: which users, which fields, what format, how many rows? Do not
> guess and write a CSV exporter for every column.

## 2. Simplicity first

The least code that meets the criteria. Nothing for an imagined future.

- No features, options, flags or configuration nobody asked for.
- No abstraction (interface, strategy, factory, base class) for something used once.
- No error handling for situations that cannot happen. Handle the ones that can.
- Every API, method and package you call must exist in this project's versions. Check it.
- If it came out at 200 lines and could be 50, rewrite it. Ask: would a senior engineer on this
  team call it overcomplicated?

> A discount rule is one function with a test, not a `DiscountStrategy` hierarchy with a
> registry, until a second rule actually exists.

## 3. Surgical changes

Every changed line should trace back to the task.

- Touch only what the task needs. Match the surrounding style, even where you would write it
  differently.
- Do not reformat, rename, reorder imports, rewrite comments or "improve" code next to your
  change. It hides the real change in the diff and breaks things nobody was testing.
- Do not refactor what is not broken. Notice dead code or a smell? Mention it; do not fix it here.
- Clean up only your own mess: remove imports, variables and functions *your* change left
  unused. Leave pre-existing dead code alone unless asked.

> Fixing a null check in `OrderService` changes that check and its test - not the quote style,
> the log messages or the method order in the rest of the file.

## 4. Goal-driven execution

Turn the task into something you can check, then loop until the check passes.

| Task | Verifiable goal |
|---|---|
| implement AC-3 | a test tagged `<ID>:AC-3` fails first, then passes |
| fix a bug | a test reproduces the bug, then passes |
| add validation | tests for the invalid inputs, then make them pass |
| refactor | the tests pass before and after, unchanged |

The approved plan (`<ID>/plan.md`) names the files and the tests. Work through it in steps, each
with its check:

```
1. <step> -> verify: <test or command>
2. <step> -> verify: <test or command>
```

Run the checks. Report what ran and what it proved, and end with an honest **Not verified**
list. "It builds" is not "it works".

## 5. The engineering standard: code a principal engineer would sign

Senior does not mean more code or more abstraction. It means the simplest design that meets the
criteria, fits this codebase, and still works, reads and changes well when the data, the load and
the team grow. Hold every change to this, in the plan and in the code.

**Fit the codebase, not your habits.**
- Put code in the layer and module where this codebase puts that kind of code, and let dependencies
  point the way they already do (UI -> application -> domain; never the domain calling the UI).
- Reuse what exists: the project's error type, logger, HTTP client, validation, config, test
  helpers. A second way of doing something the codebase already does is a maintenance cost.
- Respect the ADRs and the code standard. Disagree in the plan, not silently in the code.

**Design for change.**
- One responsibility per function and class; a function does one thing at one level of
  abstraction. Long functions are split by meaning, not by line count.
- A business rule lives in one place. Duplicated rules drift; duplicated boilerplate is fine.
- Names come from the story's domain language and say what a thing is for (`refundableAmount`,
  not `amt2`, `data`, `helper`, `manager`). Comments say *why*; the code says *what*.
- Keep logic that decides apart from code that does I/O, so the rule is tested without a database.
- Public contracts (APIs, events, schemas, file formats) stay backward compatible, or the change
  says how consumers move; a migration can be rolled back or says why not.

**Hold up at scale** (the plan's Scalability, made real in the code).
- No query or remote call inside a loop (N+1); batch it. No unbounded read: paginate or stream.
- Every network or database call has a timeout; retried work is idempotent.
- No blocking call on an async path; shared state is either immutable or guarded.
- Measure before optimising anything beyond that: clear code first, fast where it matters.

**Fail well.**
- Validate input at the boundary (request, message, file); trust it inside.
- Handle an error where something can be done about it; elsewhere let it travel with context.
  Never catch and swallow, never log and rethrow the same error twice.
- Log what an on-call engineer needs (the operation, the ids, the outcome), never secrets or
  personal data. Use the project's logger and levels.
- Security by default: parameterised queries, encoded output, least privilege, secrets from config.

**Not entry-level code.** Reject in your own diff before a reviewer does: copy-pasted blocks,
god functions and classes, magic numbers and strings, catch-all exception handlers, commented-out
code, `TODO` without a work item, speculative generality ("in case we need it"), hand-rolled
versions of what the framework or standard library already does, and tests that assert nothing.

> A refund needs the order's lines. Entry level: load lines one query per line, catch
> `Exception` and return `false`. Principal: one query for the lines through the existing
> repository, the refund rule as a pure function with its tests, the domain error the API already
> maps, and a log line with the order id and the outcome.

## Signs it is working

Small diffs that read as one change; no rewrites for overcomplication; questions asked before
the code, not after the mistake; every test tied to a criterion; a reviewer finds the code where
they expected it, named as they expected, and nothing to delete.
