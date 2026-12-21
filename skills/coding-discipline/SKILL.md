---
name: coding-discipline
description: How to write, change or review code here so the diff stays small, correct and checkable - surface assumptions before coding, write the simplest code that meets the acceptance criteria, change only what the task needs, and prove it with tests. Use when implementing a story, fixing a bug, refactoring, or reviewing a diff.
---

# Coding discipline

Four habits that prevent the most common mistakes AI agents make in code: guessing what was
meant, building more than was asked, changing code nobody asked about, and calling work done
without proof. They favour care over speed; for a one-line obvious change, use judgment.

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

## Signs it is working

Small diffs that read as one change; no rewrites for overcomplication; questions asked before
the code, not after the mistake; every test tied to a criterion.
