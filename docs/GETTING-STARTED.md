# Getting started — use imark-aidlc in any project, on any PC

This is the step-by-step version. The detail behind each step is in [ADOPTION.md](ADOPTION.md).

**Two kinds of people follow this page:**

| You are… | You do | Time |
|---|---|---|
| **The person setting up a project** (tech lead) — once per project | Parts A, B and C | **about 5 min** (+ editing the generated docs whenever you like) |
| **A teammate joining a project already set up** — once per PC | Parts A (only A1) and E | 5 min |

Day-to-day work for every role is Part F.

---

## Part A — Prepare the PC (once per PC)

### A1. Install the basics

| | Windows | macOS | Linux |
|---|---|---|---|
| **Git** | [Git for Windows](https://git-scm.com/download/win). During setup choose **"Git from the command line and also from 3rd-party software"**, and keep **"Checkout as-is, commit Unix-style"** or the default | `xcode-select --install` or `brew install git` | `sudo apt install git` (or your distro's package) |
| **A shell** | comes with Git for Windows (**Git Bash**) | built in | built in |
| **node or python** (optional) | lets `init` merge into an *existing* `.claude/settings.json` / `.gemini/settings.json`; without one it writes a `.aidlc-proposed` file to merge by hand | same | same |
| **Your AI agent** | Claude Code, Gemini CLI, Codex, Cursor or GitHub Copilot — whichever your team uses | same | same |
| **Your stack's tools** | `dotnet`, `node`/`npm`, `python`/`ruff`, `go`, `java`/`mvn`… — the formatters and linters the code standard runs (a missing tool is skipped with a note; CI still runs it) | same | same |

> **Windows, Cursor or Gemini users:** these agents run hooks with `sh`. Check it is on your PATH:
> open PowerShell and run `sh --version`. If it is not found, re-run the Git installer and pick
> *"Use Git and optional Unix tools from the Command Prompt"*, or add `C:\Program Files\Git\bin`
> to PATH. (Claude Code, Codex and Copilot do not need this.)

### A2. Install the framework, lightweight (setup person only)

Teammates do **not** need this: once a project is set up, everything it needs is inside the
project (`.aidlc/`). The framework is only needed to **set up**, **check** or **upgrade** a
project.

Install it once per PC. This downloads **only the core** — the `aidlc` command, the guardrail
engine and the stack index, a few hundred KB. When you run `aidlc init`, it fetches just the
parts your project chooses (your AI agent, your stack, your processes, your CI) and nothing else.

```sh
# macOS / Linux / Git Bash on Windows  ->  installs into ~/.aidlc
git clone --depth 1 --branch v0.3.0 --sparse https://dev.azure.com/imarkdevops/aidlc-framework/_git/aidlc-framework ~/.aidlc \
  && git -C ~/.aidlc sparse-checkout set bin engine context stacks/common
```

```powershell
# Windows PowerShell  ->  installs into %USERPROFILE%\.aidlc
git clone --depth 1 --branch v0.3.0 --sparse https://dev.azure.com/imarkdevops/aidlc-framework/_git/aidlc-framework $HOME\.aidlc
git -C $HOME\.aidlc sparse-checkout set bin engine context stacks/common
```

(Or run the repository's `install.sh` / `install.ps1`, which do the same and print the next
step.) Git uses your normal Azure DevOps login. Maintainers who change the framework clone it in
full instead (`git clone <url>`), which works the same way.

### A3. Make `aidlc` a command (optional, recommended)

| Shell | Add this | Then run |
|---|---|---|
| Git Bash / bash / zsh | `alias aidlc='sh ~/.aidlc/bin/aidlc'` to `~/.bashrc` or `~/.zshrc` | `aidlc version` |
| PowerShell | `Set-Alias aidlc $HOME\.aidlc\bin\aidlc.cmd` to your `$PROFILE` | `aidlc version` |
| cmd | add `%USERPROFILE%\.aidlc\bin` to PATH | `aidlc version` |

It should print `0.3.0`. The rest of this page writes `aidlc`; without the alias use
`sh ~/.aidlc/bin/aidlc` (or `%USERPROFILE%\.aidlc\bin\aidlc.cmd`).

> **Use Git Bash (or the macOS/Linux terminal) for `aidlc init`.** The wizard needs an
> interactive terminal to ask its questions. If it cannot find one it says so and uses the
> recommended answers instead.

---

## Part B — Decide what kind of project it is

| Your project | Structure | Run `init` in |
|---|---|---|
| One repo, backend **or** frontend (planning and code together) | **single** | the repo root |
| One repo with `backend/` and `frontend/` folders | **combined → monorepo** | the repo root |
| A planning folder for BA/QA with one or more project repos inside it (like DataPlane) | **combined → workspace** | the **planning (root) folder** — it sets up the root and every project inside it |

New or existing makes no difference to the steps: `init` sees the git history and, for an
existing project, starts the process gates in *observe* mode (they log, they do not block).

The folder must be a git repository (`git init` first if it is brand new). For a workspace,
`init` offers to `git init` the root and any part that is not a repo yet.

---

## Part C — Set up the project (setup person, once per project)

### C1. Start from a clean branch

```sh
cd path/to/your-project
git status                      # commit or stash anything in progress
git checkout -b chore/aidlc-setup
```

### C2. Run the wizard

```sh
aidlc init .
```

It detects the project and shows **one screen**:

```
Detected
  combined / monorepo:
    backend/   backend   dotnet
    frontend/  frontend  node
Recommended setup
  agents      claude cursor
  processes   BA, QA, Dev, PM, Release/Ops (templates + workflows)
  guardrails  all on; process gates enforce
  standards   git, code (per stack), security; pre-commit + commit-msg hooks; CI azure; trace check warn

? Use this setup? Enter = yes, c = customize step by step, n = cancel [yes]:
```

**Press Enter** and it is done — this is the right answer for most projects. Press **`c`** to
choose each part yourself in seven steps, in SDLC order:

| Step | What you decide | Typical answer |
|---|---|---|
| 1. Project | name, structure (single / combined), monorepo or workspace, the parts, stacks, work-item ID style, Azure DevOps org/project, default branch | accept what it detected |
| 2. AI agents | which agents your team uses; org-wide policy files? | your agents; no (Platform decides org-wide) |
| 3. BA process | set it up? minimum ACs for P1 stories | yes, 3 |
| 4. QA process | set it up? trace check off/warn/enforce, e2e command | yes, warn |
| 5. Dev process | set it up? build/test commands, feature docs; PM? Release/Ops? | yes; confirm the commands |
| 6. Guardrails | each guardrail on/off; gate mode | all on; `enforce` (new) / `observe` (existing) |
| 7. Standards | git / code / security standards, pre-commit hook, CI provider | all yes; your CI |

Either way it writes the files (about a minute) and **runs the self-test** automatically
(about 15 seconds):

```
Self-test - /path/to/your-project
  [ok]    claude   force push is refused              deny
  [ok]    claude   build command passes (fast path)   allow
  [ok]    claude   edit to aidlc.yaml is refused      deny
  [ok]    git      commit-msg rejects 'updated stuff'
Self-test passed.
```

Useful variations:

```sh
aidlc init . --yes                 # no questions, recommended answers
aidlc init . --dry-run             # show what would be written, write nothing
aidlc init . --no-test             # skip the self-test (also: --no)
aidlc init . --yes --structure combined --layout monorepo --parts api=backend,web=frontend --agents claude,cursor
```

### C3. Make the defaults yours

`init` never overwrites your files, and everything it wrote is a starting point. Edit:

| File | What to put in it |
|---|---|
| `AGENTS.md` (and `backend/AGENTS.md`, `frontend/AGENTS.md` for combined) | *What this is* (2–3 sentences) and your project's non-negotiable rules |
| `docs/standards/CODE-STANDARD.md` | your naming, error-handling and testing conventions per stack |
| `docs/standards/GIT-STANDARD.md` | your branch names and review rules, if they differ |
| `docs/standards/SECURITY-STANDARD.md` | your data classification, secret store, compliance notes (PCI, PII) |
| `aidlc.yaml` | paths, commands, high-risk paths, any guardrail you want off |
| `docs/memory.md` | the traps everyone already knows ("X looks like Y but isn't") |

If `init` wrote any `*.aidlc-proposed` file (because you already had that file), merge it into
the original by hand and delete the proposal.

### C4. Check, commit, push

```sh
aidlc doctor .                     # repeat until "0 failing"
git add -A
git commit -m "chore: set up imark-aidlc"
git push -u origin chore/aidlc-setup
```

Commit **everything**, including `.aidlc/`, `.githooks/` and the agent folders (`.claude/`,
`.gemini/`, `.codex/`, `.cursor/`, `.github/hooks/`). They are part of the project; every
teammate's agent uses them. For a **workspace**, commit and push in the root **and** in each
project repo.

### C5. Turn on the CI rules in your git host (once)

On the default branch's policy (Azure DevOps → Repos → Branches → Policies; GitHub → Settings →
Branches; GitLab → Settings → Repository):
- **require the pipeline** `init` generated to pass (this is the check nobody can skip)
- **require at least 1 reviewer**, reset on new pushes
- require a linked work item (Azure DevOps)
- require code-owner review for `.aidlc/`, `.githooks/`, `aidlc.yaml`, the agent folders and CI files

### C6. Tell the team

Share Part E of this page. For an existing project, plan to move `gate_mode` from `observe` to
`warn` to `enforce` over the next sprints ([ADOPTION.md §3](ADOPTION.md#3-existing-project-brownfield)).

---

## Part E — Join a project that is already set up (every teammate, once per PC)

1. Do **A1** (Git, your AI agent, your stack's tools). You do not need the framework.
2. Clone the project as usual and switch on its git hooks — **once per clone**:
   ```sh
   git clone <project url>
   cd <project>
   git config core.hooksPath .githooks
   ```
   For a workspace, do this in the root and in each project repo you clone.
3. Agent-specific, once:

   | Agent | Do this |
   |---|---|
   | Claude Code | nothing — it reads `.claude/settings.json` |
   | Gemini CLI | approve the project hooks when Gemini asks (they are fingerprinted) |
   | Codex | trust the project when asked, then run `/hooks` and approve the AIDLC hooks |
   | Cursor | nothing; on Windows make sure `sh --version` works in PowerShell (A1) |
   | GitHub Copilot | CLI: nothing. Cloud agent: works once `.github/hooks/aidlc.json` is on the default branch |
   | Any other agent | nothing to install; it reads `AGENTS.md`, and your commits/PRs are checked by pre-commit and CI |

4. Optional check (needs the framework, A2): `aidlc selftest .`

That's it. Open your AI agent in the project and work as usual — the guardrails run by
themselves.

---

## Part F — Daily use

### Ask your agent to run a workflow

| Agent | How you run the `write-story` workflow |
|---|---|
| Claude Code, Cursor | `/write-story` |
| Gemini CLI | `/aidlc:write-story` |
| GitHub Copilot | the `write-story` prompt file (`/write-story` in chat) |
| Codex and any other agent | "run the write-story workflow" |

Not sure what to run? Ask for the **`aidlc`** workflow: tell it your role and what you are about
to do, and it answers with the next command.

### The usual flow by role

| Role | Typical sequence | Guide |
|---|---|---|
| **BA** | `write-brd` (from your brief and attachments) → `review-artifact` → `write-prd` → `review-artifact` → `refine-backlog` → `write-story` | [guides/ba.md](guides/ba.md) |
| **QA** | `test-plan` (from the same story) → `automate-tests` → `trace-check` → `raise-bug` when needed → `qa-signoff` | [guides/qa.md](guides/qa.md) |
| **Developer** | `start-work <ID>` → `implement` → `explain-change` → **read the diff yourself** → `document-change` → `story-complete` → `create-pr` | [guides/developer.md](guides/developer.md) |
| **Tech lead** | `write-adr`, `threat-model` for high-risk work, curate `AGENTS.md` and `docs/memory.md` | [guides/tech-lead.md](guides/tech-lead.md) |
| **PM / Scrum Master** | `sprint-plan` → `standup` daily → `sprint-review` + `status-report` | [guides/pm.md](guides/pm.md) |
| **Release / Ops** | `release-plan` → `go-live-check` → `incident` when something breaks | [guides/ops.md](guides/ops.md) |

### What the guardrails do while you work

- The agent **will not write code** for a story that has no acceptance criteria — write or ask
  for the story first (`write-story`). You, typing code yourself, are never blocked.
- Dangerous commands (force push, `rm -rf` of tracked code, DB drops) are refused; risky ones
  (push, migrations, cloud CLIs) ask you first.
- Every commit checks formatting, linting and secrets on the staged files (fast: docs-only
  commits skip the linters). The commit message needs the form `feat: 12345 what changed`.
- The PR pipeline runs the same checks plus the trace check; it cannot be skipped.

Branch names carry the work item: `feat/12345-refund-api`, `fix/BUG-0007-login-loop`.

---

## Part G — Keep it up to date

When Platform releases a new version:

```sh
git -C ~/.aidlc fetch --depth 1 origin v0.4.0 && git -C ~/.aidlc checkout -q FETCH_HEAD   # the new tag
cd path/to/your-project
aidlc sync .              # refreshes .aidlc/ (engine, stacks, workflows) to the new version
aidlc doctor .
git add .aidlc && git commit -m "chore: imark-aidlc 0.4.0"
```

`sync` never touches your edited files (AGENTS.md, standards, aidlc.yaml). To add something you
said "no" to earlier (an agent, a process, a standard), change the answer by running
`aidlc init .` again: it only adds what is missing.

---

## Part H — When something goes wrong

| Symptom | Fix |
|---|---|
| `$'\r': command not found` from a hook | the scripts were checked out with Windows line endings. `git add --renormalize . && git checkout -- .aidlc .githooks` (the `.gitattributes` `init` wrote prevents it from now on) |
| Cursor / Gemini hooks do nothing on Windows | `sh` is not on PATH — see A1 |
| Codex hooks do nothing | trust the project and approve the hooks in `/hooks` |
| Commits are not checked | `git config core.hooksPath .githooks` in this clone |
| "Blocked by the task-description gate" | the branch's story has no acceptance criteria: write `docs/work/<ID>/story.md` (`write-story`), or name the branch `<type>/<ID>-<slug>` |
| A genuine emergency (hotfix, build fix) | a **person** writes `.aaid-story` in the repo root: line 1 the reason, line 2 `expires: YYYY-MM-DD`. Never committed; the agent cannot create it |
| `doctor` says a `.aidlc/` file was "edited locally" | someone changed the vendored engine. `aidlc sync .` restores it; put real changes into the framework instead |
| The wizard did not ask any questions | it found no interactive terminal; run it from Git Bash / a terminal (or answer with flags) |
| Hooks feel slow | `aidlc selftest .` prints the time per check. Most calls take the fast path; if yours do not, check that `aidlc.yaml` `source_extensions` is not listing docs (`md`, `txt`) |

Still stuck: `aidlc doctor .` prints what is wrong and the command that fixes it.
