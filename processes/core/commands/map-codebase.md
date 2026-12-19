---
description: Write or refresh the code map, a short guide to where things are in this codebase, so agents read it instead of crawling the code each session.
role: all
phase: 8
argument-hint: "[refresh | a folder to map in more detail]"
---

Write the project's code map. Every agent session that has to find its way around the code
starts by exploring: listing folders, opening files, searching. A good map replaces most of that
with one short read, which saves time and tokens on every session after this one. The map is
read often, so it has to stay short and correct: it says **where** things are, not how they work.

## Step 1 — Find the file

Read `aidlc.yaml` for `codemap_file` (default `docs/codemap.md`). If it exists, this is a
refresh: read it first and change only what is out of date. Keep what a person wrote.

## Step 2 — Look, economically

- List the top two folder levels. Skip dependency, build, generated and vendored folders
  (`node_modules`, `bin`, `obj`, `dist`, `build`, `target`, `.venv`, `.aidlc`, `vendor`).
- Read the build files (`*.csproj`, `package.json`, `pyproject.toml`, `pom.xml`, `go.mod` …)
  for the projects, their dependencies and their entry points.
- Open the entry points and one representative file per layer. Do not read every file: use
  search to confirm a pattern instead.
- Read `<memory_file>` and the ADRs' titles, so the map agrees with them.

## Step 3 — Write the map

Use this shape, at most about 120 lines. Paths are relative to the repository root.

```
# Code map - <project>
<!-- Where things are, for people and agents. Refresh with /map-codebase when the structure
     changes. Last refreshed: YYYY-MM-DD. -->

## In one paragraph
<what the system is made of and how a request flows through it, 3-5 lines>

## Modules
| Path | What it holds | Depends on |
|---|---|---|

## Entry points
<the API host, the jobs, the UI shell, the CLI: one line each, with the file>

## Where to add …
| To add … | Put it in … | Copy the pattern from … |
|---|---|---|
| an API endpoint | | |
| a database table / migration | | |
| a UI page | | |
| a test | | |

## Conventions you cannot see from one file
<naming, layering rules, the one way errors / logging / config are done here; link the memory
 entry or ADR instead of repeating it>

## Do not touch
<generated code, vendored code, files owned by another team, with the reason>
```

Rules:
- **Where, not how.** One line per row. Behaviour belongs in feature docs; decisions in ADRs;
  gotchas in `<memory_file>`. Link to them instead of copying them.
- **Only what you saw.** Every path in the map must exist. Leave a row out rather than guess.
- **No secrets, hostnames, connection strings or customer data.**

## Step 4 — Confirm

Show a summary of what was mapped and what changed since the last refresh, and say how many
lines the map has.

```
Next: carry on - agents now read <codemap_file> before exploring the code
```
