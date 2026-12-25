# aidlc — the AI-assisted development lifecycle

One framework that any project adopts, new or existing, in any language, with any AI
coding agent. It gives every role a defined part in the cycle: BA, QA, developer, tech lead,
PM and release/ops. It gives the AI agents guardrails that bind them. It also generates the
git, code and security standards a project is held to. **AI drafts, a named person decides**,
and every phase has an owner who signs its output.

> Version: see [VERSION](VERSION). History: [CHANGELOG.md](CHANGELOG.md).

## Who it is for

| Role | What the framework gives you | Guide |
|---|---|---|
| **BA / Product Owner** | PRD, story and backlog workflows; a review verdict before a story reaches a sprint | [docs/guides/ba.md](docs/guides/ba.md) |
| **QA** | test plans traced to acceptance criteria, automation, bug intake, the trace check, sign-off | [docs/guides/qa.md](docs/guides/qa.md) |
| **Developer** | start → implement → explain → document → complete → PR, with gates that keep the agent honest | [docs/guides/developer.md](docs/guides/developer.md) |
| **Architect** | technical design, design review, technology choices, ADRs, threat models; the CI design check | [docs/guides/architect.md](docs/guides/architect.md) |
| **Tech Lead** | onboarding a repo, high-risk review, gate rollout, AI review and coverage in CI | [docs/guides/tech-lead.md](docs/guides/tech-lead.md) |
| **PM / Scrum Master** | sprint plan, standup, status report, sprint review and `aidlc metrics` | [docs/guides/pm.md](docs/guides/pm.md) |
| **Release / Ops** | release plan and notes, go-live checklist, incident and postmortem | [docs/guides/ops.md](docs/guides/ops.md) |

Each person chooses a role when they join a project (`aidlc join`), and the role decides what
their AI agent may change. The architect may change everything. A developer may change
everything except architecture decisions. QA may change test code and documents. Ops may change
CI/CD and deployment files and documents. BA and PM may change documents only. The person who sets the project up is its architect. See
[docs/ROLES.md](docs/ROLES.md).

## Supported AI coding agents

| Tier | Agent | How the rules bind it |
|---|---|---|
| 1 | **Claude Code** | native hooks on all five events (prompt, pre-edit, pre-shell, post-edit, stop), plus pre-commit and CI |
| 1 | **Antigravity CLI** (`agy`, Gemini CLI's successor) | native hooks in `.agents/hooks.json` (the prompt check runs once per prompt; a crashed hook fails open), plus pre-commit and CI |
| 1 | **Gemini CLI** (legacy) | native hooks on all five events, plus pre-commit and CI. Antigravity CLI does not load them |
| 1 | **OpenAI Codex** | native hooks on all five events (edits arrive as `apply_patch`), plus pre-commit and CI |
| 1 | **Cursor** | native hooks (the prompt hook can block but cannot add context), plus pre-commit and CI |
| 1 | **GitHub Copilot** (CLI, cloud agent) | pre-tool, post-tool and stop hooks (the prompt hook cannot block), plus pre-commit and CI |
| 2 | **Any agent that reads `AGENTS.md`** (Windsurf, Cline, Aider, Junie, Amazon Q, …) | context and workflows from `AGENTS.md`; enforcement through pre-commit and CI only |

One engine serves them all: POSIX `sh` scripts in `.aidlc/hooks/`, with a thin adapter per
agent. [docs/AGENTS.md](docs/AGENTS.md) has the full matrix and how to add another agent.

## Supported stacks

Each stack is one file in [`stacks/`](stacks/). It covers detection, source extensions, the
build, test, format and lint commands, dependency scanning, extra security rules, and default
standard files. A monorepo can use several.

`dotnet` · `java` (Maven/Gradle) · `kotlin` · `node` (JS/TS: Angular, React, Next, Vue, NestJS,
Express) · `python` (Django, FastAPI, Flask) · `go` · `rust` · `php` (Laravel, Symfony) ·
`ruby` (Rails) · `swift` · `dart` (Flutter) · `cpp` (CMake) · `scala` · `elixir` · `sql` · `generic`

Adding a language means adding one `.conf` file. No script changes.

## Quick start

```sh
# 1. Adopt it in a new or existing project: a wizard walks seven steps in SDLC order
#    project -> AI agents -> BA -> QA -> Dev (+PM, Ops) -> guardrails -> git/code/security standards
sh path/to/aidlc/bin/aidlc init <dir>

#    non-interactive, recommended defaults (new repo: gates enforce; existing repo: gates observe)
sh path/to/aidlc/bin/aidlc init <dir> --yes

# 2. Check the result (exit status 0 = clean; a combined project checks every part)
sh path/to/aidlc/bin/aidlc doctor <dir>

# 3. Later: upgrade the vendored engine to this framework version
sh path/to/aidlc/bin/aidlc sync <dir>
```

Every step asks first, and **every "yes" generates default files** the team then edits to fit
the project. `init` never overwrites a file: if it cannot merge, it writes
`<file>.aidlc-proposed` next to the original. Running it again is harmless.

It supports both project structures:

| Structure | Example | Setup |
|---|---|---|
| **single** | a backend-only or frontend-only repo | everything in that repo |
| **combined, monorepo** | one repo with `backend/` and `frontend/` | shared setup at the root; per part a layered `aidlc.yaml`, nested `AGENTS.md`, stack configs; one CI building every part |
| **combined, workspace** | the DataPlane model: a planning repo with each part as its own repo inside | BA/QA/PM setup in the planning repo; each part gets its own engine, hooks, CI and code standard, reading stories from the planning repo |

What it generates, in brief:
- `aidlc.yaml` records your answers (root, plus one per part).
- `AGENTS.md` (and `CLAUDE.md`) gives every agent its context; combined projects get a nested
  `AGENTS.md` per part.
- `.aidlc/` holds the engine, the selected stacks and the workflows of the processes you chose.
- Each agent you selected gets its hook config and its workflow commands.
- `.githooks/` gets pre-commit and commit-msg hooks.
- `docs/standards/` gets the GIT, CODE (a section per stack and per part) and SECURITY standards,
  plus `.editorconfig` and each stack's linter and formatter configs. `CONTRIBUTING.md` at the
  root tells a newcomer how to join, branch, commit and open a pull request.
- The branch and commit rules are settings in `aidlc.yaml` (`branch_prefixes`, `commit_*`), with
  `feature/<ID>-<slug>` and `feat(scope): subject (#ID)` as the defaults. The agent, pre-commit,
  commit-msg and CI all check them.
- `docs/templates/` gets the artifact templates of the processes you chose.
- You get a CI pipeline and a PR template.

**New here? Follow [docs/GETTING-STARTED.md](docs/GETTING-STARTED.md)** - every step, on any PC. The wizard in detail: [docs/ADOPTION.md](docs/ADOPTION.md).

## The lifecycle at a glance

Full contract: [docs/SDLC-PHASES.md](docs/SDLC-PHASES.md).

| # | Phase | Owner | Workflows | Exit gate |
|---|---|---|---|---|
| 0 | Onboard | Tech Lead | `aidlc init`, `aidlc doctor`, `requirements-from-code`, `map-codebase`, `remember` | doctor clean |
| 1 | Requirements | BA | `import-sources`, `write-brd`, `write-prd`, `review-artifact` | BRD + PRD verdict READY; `trace-check --plan` clean |
| 2 | Design | Architect | `write-design`, `review-design`, `tech-stack-decision`, `write-adr`, `threat-model` | design READY; ADRs accepted; threat model for high-risk scope (CI design check) |
| 3 | Backlog & Plan | BA, PM, QA | `refine-backlog`, `write-story`, `test-plan`, `sprint-plan` | Definition of Ready |
| 4 | Build | Developer | `start-work`, `plan-change`, `implement`, `review-code`, `debug`, `explain-change`, `document-change`, `story-complete`, `fix-build` | plan approved before code; every AC met, developer review written |
| 5 | Test | QA | `test-plan`, `automate-tests`, `trace-check`, `raise-bug`, `qa-signoff` | sign-off PASS |
| 6 | Review & Merge | Dev + reviewer | `create-pr`, reviewer agents, `fix-build` | CI green (incl. coverage, design check, AI review), human approval |
| 7 | Release | Ops | `release-plan`, `go-live-check` | go-live GO, signed |
| 8 | Operate & Learn | Ops, PM, all | `incident`, `sprint-review`, `status-report`, `remember` | actions owned, lessons in memory |

Ask the `aidlc` workflow "I'm a QA and the story is merged, what now?" and it answers from
this table. Commands are named differently per agent:
- `/write-story` in Claude Code, Cursor and Antigravity CLI
- `/aidlc:write-story` in Gemini CLI (legacy)
- a prompt file in Copilot
- in Codex and tier-2 agents, ask for "the write-story workflow"

## The enforcement layers

| Layer | What | Binds | Bypassable? |
|---|---|---|---|
| A. Org policy | machine `policy.yaml` + org hook configs per agent (`aidlc policy`) | the agent | no |
| B. Guardrails | `.aidlc/hooks/` via each agent's hook config | the agent | no, if locked by A |
| C. Project context | `AGENTS.md`, `aidlc.yaml`, ADRs, `docs/memory.md` | everyone's agent | it's the team's |
| D. Git + CI | pre-commit, commit-msg, CI pipeline, branch policy | everyone | pre-commit yes (`--no-verify`, which the agent is denied); **CI no** |

Process gates bind **the agent only**. These are "no acceptance criteria, no generated code",
"no code before the story is reviewed READY" (the ready gate), "no code before the developer
approves the implementation plan, and then only in the files it names" (the plan gate) and
"document the feature before the turn ends". A developer typing code by hand is held only
to the code and security standards. Those bind everyone, at four fixed points:
- after each agent edit
- at the end of the agent's turn
- at commit
- at the pull request

The pull request adds three checks that bind everyone, each `off`, `warn` or `enforce` in
`aidlc.yaml`:
- **design check**: a change to `high_risk_paths` must carry or cite an ADR or threat model;
- **coverage gate**: line coverage from the tests' reports must reach `coverage_min`;
- **AI code review**: the `code-reviewer` agent runs headless on the diff, and BLOCKER findings
  fail the build.

## Repository layout

Each top-level folder is a **component**. A lightweight install (`install.sh` / `install.ps1`)
downloads only the core; `aidlc init` fetches the other components a project chooses, and a
project receives only the files of what it chose.

```
install.sh  install.ps1         lightweight install: a sparse clone of the core   (core)
bin/aidlc  bin/aidlc.cmd        init (wizard) · doctor · selftest · sync · policy   (core)
engine/                         dispatcher, guardrails, security/code standard, trace check, extract-text   (core)
context/AGENTS.md               the shared agent context template   (core)
stacks/index.txt                every stack's detection rules, so detection needs no download   (core)
stacks/<name>/                  stack.conf + default tool configs + CODE-STANDARD section   (per stack)
agents/<name>/                  adapter.sh (hook answers in that agent's format); claude/CLAUDE.md   (per agent)
processes/<name>/               commands/ (workflows), agents/ (reviewers), templates/   (per process)
standards/                      git/ code/ security/ documents, pre-commit, commit-msg   (when a standard is chosen)
ci/<provider>/                  azure / github / gitlab pipeline   (per CI provider)
docs/  tests/                   for maintainers: never downloaded by the lightweight install
```

| A project chooses | It receives | Not |
|---|---|---|
| Claude only | `CLAUDE.md` with the rules, `.claude/`, the Claude adapter | `AGENTS.md`, other agents' configs |
| Antigravity / Codex / Cursor / Copilot / Gemini | `AGENTS.md` (+ `CLAUDE.md` importing it if Claude too), their configs and adapters | anything for unselected agents |
| .NET | `dotnet.conf`, .NET code-standard section, .NET tool configs | other stacks' files |
| a guardrail off | — | its script |
| no Codex / Copilot | — | the Windows `.ps1` shim |

## Contributing to the framework

The framework is code, and it gets the same treatment as product code: changes go through a PR,
`sh tests/run-all.sh` must pass on Linux and on Windows Git Bash, and each release gets a semver
tag and a CHANGELOG entry. How to set up, where each kind of change goes, and the review rules:
**[CONTRIBUTING.md](CONTRIBUTING.md)**.

## Documentation

- **[docs/GETTING-STARTED.md](docs/GETTING-STARTED.md): start here** — set it up in any project on any PC (Windows, macOS, Linux), join a project already set up, daily use, upgrades, troubleshooting
- [docs/SDLC-PHASES.md](docs/SDLC-PHASES.md): phases, roles, artifacts, Definition of Ready and of Done, traceability
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): engine, adapters, stack registry, what `init` generates
- [docs/ADOPTION.md](docs/ADOPTION.md): adopting it in a new or existing project, rollout, branch policy, migration
- [docs/CONFIGURATION.md](docs/CONFIGURATION.md): every `aidlc.yaml` key
- [docs/AGENTS.md](docs/AGENTS.md): per-agent support matrix, and adding a new agent
- [docs/guides/](docs/guides/): one guide per role
