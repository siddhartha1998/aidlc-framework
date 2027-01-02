# Changelog

All notable changes to aidlc. Versions follow [semver](https://semver.org): a project
bumps its pinned version deliberately with `aidlc sync`.

## 0.12.0 — each gate runs only for its own case: faster prompts and edits, fewer tokens

### Each gate runs only for its own case

Every prompt, even "hi", was checked against the story, the plan and the role, which added seconds
and tokens. Every gate stays on, but now runs only when it applies:

- **Prompts:** the work item, acceptance criteria, plan and role are looked at only when the prompt
  asks for a code change or runs `implement`, `plan-change`, `debug` or `fix-build`. Other workflows
  get the role check and their next steps. A greeting, a question or a document request gets nothing.
- **Edits:** unchanged rules, whatever the prompt said. They run in order and the first that fails
  answers: role, work-item id, description, criteria, ready gate, plan gate.
- **Security scan once per turn:** `guard_security_edit` now scans everything the agent edited at
  the end of its turn, not after each edit. It still sends the agent back to fix a finding, runs
  with `guard_quality: off` and in git worktrees, and commit and CI scan as before. A secret can
  therefore be on disk until the turn ends.
- **Faster hooks:** the dispatcher, the story gate and the security scan start far fewer processes.
  The security scan's rules and findings are the same.

### Tests pass on a fresh Linux machine

- The join and init suites no longer wait for an answer when `tests/run-all.sh` is started from a
  terminal (`tests/no-tty.sh`), and the connect suite no longer depends on the machine's own Git
  credential helper.

### Existing projects

1. Update the framework on your PC to `v0.12.0`, then run `aidlc sync` in the project and commit
   `.aidlc/`.
2. No setting changes, and every gate that was on stays on.

## 0.11.0 — git conventions you configure, checked everywhere; the engineering standard; CONTRIBUTING.md

The branch and commit rules were written into the scripts: the prefixes were fixed, nothing
checked a branch name before the pull request, and a team could not change the commit form. Now
they are settings in `aidlc.yaml` that an architect changes by PR, with common defaults, and the
same rule is checked at every point: when the agent creates a branch, at every commit, and in CI.

### Branch names

- **New settings:** `branch_prefixes` (the allowed `<prefix>/` list) and `branch_require_id`
  (`yes`: a story, task or bug branch carries its work-item id right after the prefix).
- **Default for new projects:** `feature bugfix fix hotfix refactor docs test release chore`, plus
  `task subtask epic spike`. A branch is `<prefix>/<ID>-<slug>`, the slug in lower case with
  words joined by single hyphens: `feature/1234-merchant-onboarding`,
  `bugfix/1235-transaction-timeout`. Improvements (`refactor/`, `docs/`, `test/`, `chore/` ...)
  may leave the id out (`docs/api-reference`); `release/<version>` is checked for its form only.
- **Checked in three places**, with one message that says what is wrong and suggests a name:
  - **the agent** (`bash-guard.sh`): `git checkout -b`, `git switch -c`, `git branch <name>`,
    `git branch -m` and `git worktree add -b` with a name that breaks the rule are refused, in
    every agent. `start-work` builds the name from `branch_prefixes`;
  - **pre-commit**: a commit on a misnamed branch is refused, for people too
    (`git branch -m <new-name>` fixes it);
  - **CI** (`work-item-check.sh`, with `work_item_mode` on): the pull request's source branch.
- `main`, `develop`, the default branch and dependency-bot branches are never checked.

### Commit messages

- **Default form:** `<type>(<scope>): <subject> (#<ID>)`, for example
  `feat(identity): add new feature for processing payments (#1234)`. The scope and the `(#ID)`
  are optional in the form; a trailing `(#1234)` now counts as naming the work item.
- **New settings:** `commit_types`, `commit_require_id` (the types that must name a work item;
  new projects: `feat fix`), `commit_max_length` (72) and `commit_pattern` (a regular expression
  that replaces the default form, for a team with its own standard). The commit-msg hook and the
  CI check of every commit in a PR read them.

### The engineering standard: plans and code a principal engineer would sign

The agents were told to keep code small, but not what well-designed code looks like, so a short
diff could still land in the wrong layer, repeat a rule or fall over at 10x the load.

- **`coding-discipline` skill, new section 5:** fit the codebase (its layers, ADRs and helpers);
  design for change (one responsibility per unit, a business rule in one place, domain names,
  decisions apart from I/O, compatible public contracts); hold up at scale (no N+1, no unbounded
  reads, timeouts, idempotent retries, no blocking on async paths); fail well (validate at the
  boundary, never swallow, useful logs without secrets); and the entry-level habits to reject.
  Simplicity first still holds: senior means the simplest design that lasts, not more abstraction.
- **`/plan-change`** weighs a fifth dimension, **Fit with this project**, and reviews the plan as
  a principal engineer would before the developer sees it. The plan template asks for it.
- **`/implement`** holds the code to that standard; the **code-reviewer** agent gains a
  "Design and scale" check; every agent's `AGENTS.md` carries a one-line summary.
- Existing projects: `aidlc sync` brings the new `/plan-change`, `/implement` and code-reviewer
  (they live in `.aidlc/`). The skill (`.claude/skills/`, `.agents/skills/`), the plan template
  (`docs/templates/plan-template.md`) and the `AGENTS.md` section are the team's own copies and are
  never overwritten: delete a copy you have not edited and run `aidlc sync` (skill) or `aidlc init`
  (template) to get the new one, or merge the new text by hand.

### CONTRIBUTING.md

- **In projects:** `aidlc init` writes `CONTRIBUTING.md` at each repository's root when the git
  standard is on: joining, branches, commits, the code and security checks, pull requests and
  working with AI agents. Never overwritten.
- **In the framework:** a new `CONTRIBUTING.md` (set-up, where each kind of change goes, tests,
  conventions, releases) replaces the README's "Releasing a change" section.

### Existing projects

Nothing changes until you choose it: a missing `branch_prefixes` means branch names are not
checked, and a missing `commit_require_id` keeps the old rule (every type except `chore`, `docs`,
`ci`, `build` and `style` names a work item). To adopt:

1. `aidlc sync` brings the engine, including the new `branch-check.sh`.
2. Re-run `aidlc init` (it never overwrites a file you changed):
   - `.githooks/pre-commit` gains the branch check;
   - an unchanged `.githooks/commit-msg` is replaced by the one that reads the `commit_*` keys;
     one the team edited is kept, with the new one beside it as `commit-msg.aidlc-proposed`;
   - `CONTRIBUTING.md` is written if the project has none.
3. Add the keys to `aidlc.yaml` by PR (docs/CONFIGURATION.md §4) and update
   `docs/standards/GIT-STANDARD.md` to match.

Also fixed: re-running `aidlc init` could not add the role check to a pre-commit written from the
current template (the line it looked for had changed); it now finds it.

## 0.10.0 — the implementation-plan gate: the developer approves the plan before any code

Until now the agent went straight from acceptance criteria to code, and the developer first saw
the approach in the diff, after the work was done. Now the agent proposes the plan, the developer
shapes and approves it, and only then is code written: the developer knows what will change
before it changes, and the best solution is chosen on purpose.

- **New `/plan-change` workflow** (dev, phase 4). Before any code, the agent weighs **at least two
  genuinely different approaches**, writing out each one's performance (cost per call, queries,
  I/O), scalability (10x data, users, concurrency) and maintainability. It chooses one, says what
  the choice trades away, and writes `<work_dir>/<ID>/plan.md` from the new `plan-template.md`:
  goal and scope, options, the chosen approach, **files to change**, tests, risks and rollback. The
  developer refines it in chat.
- **The person approves; the agent cannot.** The developer types `approve plan` (or `approve the
  plan`, `plan approved`) in the agent's chat. The prompt hook, which runs for the person's own
  prompt and never for anything the agent writes, does the rest:
  - it checks the plan is complete;
  - it stamps **Plan approved by** (git name, email, time) and **Plan fingerprint** (a hash of the
    plan's content) into `plan.md`;
  - it records the approval in `.git/aidlc-plans/<ID>`, which no agent can write.

  An agent edit that writes either approval line is refused in every agent, as the developer
  sign-off already was.
- **The plan gate** (`plan_gate: off | observe | warn | enforce`), in the story gate, so it covers
  edits and shell writes in every agent:
  - no code for a story, task, sub-task or bug until its plan is approved;
  - after approval, code only in the files section 4 lists (named files, folders ending in `/`, or
    globs);
  - **any change to the plan withdraws the approval**, because the fingerprint no longer matches,
    so a plan that grows a file or changes approach goes back to the developer;
  - a plan approved on another PC, or with approval lines not written by the prompt, is approved
    again on this one.

  The developer's unit tests wait for the plan like the code; test code written by QA
  (`aidlc role qa`) does not, and is never limited to the plan's files. Improvements, research spikes and dated `.aaid-story` exemptions need no plan. With
  roles on, only a developer or architect approves.
- **Every prompt says where the plan stands** (none, draft and what is missing, changed since
  approval, or approved by whom), and the next step offered is `/plan-change` until it is
  approved. `/start-work`, `/implement` and `/debug` follow the new order.
- **CI** (`work-item-check.sh`, step 5): a pull request that changes code needs an approved plan
  whose fingerprint still matches. This is a problem with `plan_gate: enforce`, and a note
  otherwise.
- **init** asks for the plan gate right after the process gate mode and defaults to that answer
  (new project: `enforce`; existing project: `observe`). `doctor` reports it, and the CODE
  standard's guardrail table lists it.
- **Existing projects:** a missing `plan_gate` key means `observe`. The agent is reminded to plan
  first, and `.git/aidlc-audit.log` gets a `would-deny` line, but nothing is blocked. Run
  `aidlc sync` for the engine, re-run `aidlc init` to add the `/plan-change` command and
  `plan-template.md` (it never overwrites a file), then set `plan_gate: warn` and later
  `enforce` by PR. With `work_item_mode` on in CI, the plan check comes with `aidlc sync`.
- The Claude Code adapter now shows the person a hook's note (such as "Plan approved") together
  with the context it gives the agent.

## 0.9.0 — Antigravity CLI support; security check fixed

### Antigravity CLI support (Gemini CLI's successor)

Google replaced Gemini CLI with **Antigravity CLI** (`agy`) on 2026-06-18. Antigravity never
loads hooks from `.gemini/settings.json`, renames the hook events and tools, and sends a
different payload. So **a project set up for `gemini` runs without guardrails under `agy`**, and
nothing reports it.

- **New `antigravity` agent.** `init` writes:
  - `.agents/hooks.json`, in Antigravity's native format: `PreToolUse` for `write_file`,
    `edit_file`, `run_command` and MCP calls; `PostToolUse`; `Stop`; and `PreInvocation` for the
    prompt;
  - the workflows as skills (`.agents/skills/<name>/`, run as `/<name>`);
  - the tracker's MCP server in `.agents/mcp_config.json`.
- **The prompt check runs once per prompt.** There is no per-prompt event in a workspace hooks
  file, so the prompt hook runs before every model call, and the engine acts only on the first
  call of each new prompt. A refused prompt shows the person an error and ends the turn before
  the model is called.
- **The engine reads Antigravity's payload:**
  - camelCase fields;
  - the tool call in `toolCall.args` with capitalised keys (`Path`, `Content`, `CommandLine`,
    `Target`, `Replacement`);
  - `call_mcp_tool` with `ServerName` and `ToolName`;
  - `continuationActive`.

  The developer sign-off guard covers `edit_file` and `write_file`.
- **Antigravity has a real "ask"**, so MCP changes and risky commands ask the person instead of
  being refused.
- **Detection and checks:**
  - `init` picks `antigravity` on a PC with `agy`, or when the project already has
    `.agents/hooks.json` or `.agents/mcp_config.json`.
  - `doctor` checks `.agents/hooks.json`, and warns a project that still has only `gemini` on a
    PC with `agy`.
  - `join`, the self-test and `aidlc policy` (`antigravity/hooks.json` for
    `~/.gemini/config/hooks.json`) cover it too.
- **`gemini` stays, marked legacy**, for teams still on Gemini CLI.
- **Caveats** (in `docs/AGENTS.md`):
  - Antigravity **fails open**: a hook that crashes or times out lets the action through, so
    pre-commit and CI matter more.
  - On Windows, hooks run through `cmd.exe`, so Git's `sh` must be on `PATH`.
  - The hook's working directory and the CLI's trust prompt are not documented, and this has not
    yet been run in a live `agy` session.

### Fixed: the security check missed most files (all agents, commit time, CI)

The "any file" rules (cloud keys, tokens, private keys: the `*` rules) expanded `*` to the file
names in the folder the check ran from. A secret in `src/config.ts` was reported only if a file
named `config.ts` also sat in that folder. This affected the edit-time check for every agent, the
pre-commit check and the CI check, and had been there since the first release. The patterns are
now matched as patterns.

- **Run `aidlc sync`** to get the fix. Then run
  `sh .aidlc/hooks/security-check.sh --files $(git ls-files)` once over the code, because
  secrets committed before the fix were not caught.
- **Tests:** two regression tests (a sub-folder file, checked from another folder); 20
  Antigravity cases in `tests/run-adapters.sh` and 19 in `tests/run-init.sh`.

## 0.8.0 — fewer tokens, better code: compact guidance, code map, coding-discipline skill

**Fewer tokens, better code.**

- **Compact prompt guidance** (`context_mode`, new key, default `compact`). The guidance the prompt
  hook adds (issue gate, role, next steps) used to be re-sent in full, about 450 tokens, on every
  prompt.
  - It now goes in full once per session. While it is unchanged, later prompts carry only its
    headline lines and next-step list, about a third of the size.
  - It goes in full again when it changes, on every 8th repeat (a long chat may have been
    summarised) and in a new session.
  - Paths inside the project are relative.
  - `context_mode: full` restores the old behaviour.
  - The hard gates (pre-edit, stop, pre-commit, CI) do not depend on the agent remembering it.
- **Code map.** The new `map-codebase` workflow writes `docs/codemap.md` (`codemap_file`): a short
  guide to the modules, entry points and "where to add" patterns.
  - `AGENTS.md` tells every agent to read the map and the memory's *Gotchas* before exploring the
    code.
  - `document-change` updates the map's rows when the structure changes.
- **Working economically.** A new section in `AGENTS.md`: search, then read only the part you
  need; do not re-read; answer with the change, not the file; `/remember` what took effort.
- **Agent skills.** `init` writes the new `coding-discipline` skill to `.claude/skills/`
  (Claude Code) and `.agents/skills/` (Codex, Gemini CLI, Copilot). It covers four habits: think
  before coding, simplest code that meets the criteria, surgical changes, and checkable goals
  (a failing AC-tagged test first).
  - It follows the principles collected in
    [andrej-karpathy-skills](https://github.com/multica-ai/andrej-karpathy-skills), rewritten for
    this framework.
  - `AGENTS.md` carries the short version, so the rules hold even when the skill is not loaded.
  - It replaces the two older rules it overlapped (whose numbering had a duplicate 6).
- **Skills are protected and kept.** `.agents/` joins the guardrail paths: the agent cannot
  rewrite its own skills, and CODEOWNERS covers them. `aidlc sync` adds a skill that is missing and
  never overwrites one the team has edited.
- **Tests:** a new `tests/run-economy.sh` (32 checks).

## 0.7.1 — progress bar for init, join, sync and selftest

- **Progress bar for `init`, `join`, `sync` and `selftest`.** It works like `apt` or `docker pull`:
  one line stays at the bottom of the log while the steps print above it, and it names the step
  under way, for example
  `[ 41%] [##########...............] api/: agent hooks: claude`.
  - Steps are weighted by how long they take, so the bar moves at an even pace. The self-test is the
    heaviest step.
  - On a lightweight install, the bar also shows each component while it downloads.
  - The bar appears only when the output is a terminal. A pipe, a file, CI or a test gets the plain
    log, byte for byte as before.
  - `AIDLC_NO_PROGRESS=1` turns the bar off. `AIDLC_PROGRESS=always` draws it without a terminal
    (for tests).

## 0.7.0 — the pull request enforces the process: work item, commits, developer sign-off, architects

Until now "no acceptance criteria, no code" bound only an agent running the hooks, and roles only
the agent and the pre-commit hook. Code typed by hand, written in an agent without hooks, or
committed with `--no-verify` reached the pull request unchecked. CI now checks it, where nobody can
skip it:

- **Work-item check** (`work_item_mode`, new key; `init` writes `enforce` for a new project, `warn`
  for an existing one; `off` when missing): the branch is `<type>/<ID>-<slug>` (improvements such as
  `chore/` may omit the id; `main`, `develop`, `release/*` and dependency bots are not checked); the
  story or bug exists, a story with written acceptance criteria; no code on an epic branch; every
  commit follows the commit standard; and when code changed, **Developer review** and **Reviewed
  by** in the Implementation record are filled in. Stories in a separate planning repo: check it
  out next to the service repo in CI, or only the branch and commits are checked.
- **The agent cannot sign off for the developer.** Writing a filled-in *Developer review* or
  *Reviewed by* is refused in every agent (edit, whole-file write, Codex patch, Copilot); edits
  around an existing sign-off, and rewrites that keep it, pass. The bug template gains both fields.
- **Role check in CI** (`role-check.sh --ci`, follows `role_mode`): commits that change an ADR, a
  design, a threat model or `aidlc.yaml` must be authored by an email in `architects:`, read from
  the **target** branch so a pull request cannot add its own author.
- **CODEOWNERS**: on GitHub and GitLab, `aidlc init` writes one from `architects:` (architecture
  decisions and guardrail files); on Azure Repos it says to add path-based required reviewers.
  `aidlc doctor` warns when it is missing.
- The CI templates (Azure, GitHub, GitLab) run both checks; `aidlc sync` vendors
  `work-item-check.sh`. Existing projects: add `work_item_mode: warn` to `aidlc.yaml`, run
  `aidlc sync`, and copy the two new steps from the framework's `ci/` template into your pipeline.
- Fixed: the hook's duplicate-call replay keyed an edit only by its file, so two different edits
  to one file within 10 seconds shared one decision; the key now includes the sign-off lines.

## 0.6.0 — next-step suggestions, repository-deletion and role-escalation guardrails, simpler `aidlc connect`, faster init

**The agent ends with what you can run next.** After a workflow (`/implement`, `/aidlc:write-prd`,
"run the test-plan workflow") or any request that changed something, the reply ends with a short
*Next steps* list — e.g. after `/implement`: `/review-code`, `/explain-change`,
`/document-change`, `/story-complete` — best fit first, each with a reason. Only workflows your
role runs are offered; the others are named under *Hand over to* with their role (a QA engineer
sees `/implement (dev)`, not a command to run). Commands are written the way each agent runs
them (`/name`, Gemini `/aidlc:name`, Codex "run the name workflow"). Each workflow lists what
follows it in a new `next:` front-matter line; for free-form prompts the issue gate picks the list
from the branch's state (nothing built yet, code without docs, code and docs done). Claude Code,
Gemini and Codex get the list from the prompt hook; Cursor and Copilot follow the same rule in
`AGENTS.md`.
- **New workflow `/review-code`** (developer): an independent review of the current change at any
  point of the build — the code-reviewer and, for `high_risk_paths`, security-reviewer agents —
  that reports blocking / should-fix / consider findings and changes nothing.

**Fixed:** `aidlc join` stopped with "CHECK: unbound variable" when a tracker CLI was missing;
on Git for Windows, vendored workflows kept CRLF and `aidlc doctor` then reported each one as
edited locally (the CR check needed `grep -U`).

**Guardrails added**
- **Deleting a repository or a project through the API is refused**, not just asked: a `DELETE`
  to `repos/<owner>/<repo>` (GitHub), `_apis/git/repositories/<id>` or `_apis/projects/<id>`
  (Azure DevOps), `api/v4/projects|groups/<id>` (GitLab), by `curl`, `gh api`, `glab api`,
  `Invoke-RestMethod` or `az devops invoke --resource repositories|projects`. (`az repos delete`,
  `gh repo delete`, `glab repo delete`, MCP delete tools and prompts such as "delete the repo"
  were already refused.) Other API `DELETE`s still ask.
- **The agent cannot change the person's role or git identity**: `aidlc role <role>`,
  `aidlc join --role`, `git config aidlc.role` (set, `--unset`, `--edit`), `git config
  user.email|user.name` (the architect role is granted by the email), and any write to `.git/`
  (edit tool or shell) are refused. Reading them passes. `.git/` is now a protected path.

**`aidlc connect` does more of the setup itself**, each step a Y/n question: it installs a
missing `az`, `gh`, `glab` or Node.js (winget / brew), takes `GITHUB_TOKEN` from the person's
`gh` sign-in, and adds the Windows Claude Code `cmd /c` override for the Azure DevOps MCP
server. New guide: [docs/CONNECT.md](docs/CONNECT.md) (what it checks per tracker, CLI vs MCP,
where sign-ins are kept, what an agent may do once connected, troubleshooting, by hand).

**init is about 4x faster on Windows** (132 s → 29 s for a single repo without the self-test):
the workflow list and its metadata are read once (one awk), stack detection is one awk, vendored
files are copied and hashed in one process per folder, `aidlc.yaml` keys are read with one
process, and output lines and file writes start no processes.

## 0.5.2 — installer fixes

- **`install.ps1` no longer stops on git's "Note: switching to ..." message.** Windows
  PowerShell 5.1 turned git's stderr into an error and ended the install. Native commands now
  run with `ErrorActionPreference = Continue` and are judged by their exit code; the detached-HEAD
  advice is switched off. A failure prints its reason and **returns** instead of `exit`, which
  under `irm | iex` closed the PowerShell window.
- **`aidlc path` leaves no user variable behind.** 0.5.1 also wrote `AIDLC_HOME` to the user
  environment; a stale value then sent the next install to that folder. It now only adds to the
  user PATH (a throwaway variable is written and removed to make open programs reload it).
  `install.ps1` prints `Using AIDLC_HOME=...` when one is set.
- **`aidlc path` refuses a temporary folder** (`/tmp`, `...\Temp\...`), so a test run or an
  unpacked download is never put on PATH.
- **Tests never touch the PC's real PATH, shell startup files or user variables**
  (`AIDLC_NO_PATH=1`, `AIDLC_PATH_WINDOWS=no` in every test script).

If 0.5.1's install went to a Temp folder on your PC: remove the `AIDLC_HOME` user variable and
that folder's `bin` from your user PATH, then install 0.5.2.

## 0.5.1 — `aidlc` is a command everywhere; teammates need nothing installed

- **One-line install puts `aidlc` on PATH.** `install.ps1` and `install.sh` now run the new
  `aidlc path`: on Windows the framework's `bin` goes into the user PATH (cmd and PowerShell run
  `aidlc.cmd`, Git Bash runs the script; `%VARIABLES%` in the PATH are kept), on macOS/Linux/Git
  Bash a PATH line goes into `~/.bashrc` / `~/.zshrc`. Idempotent. `AIDLC_NO_PATH=1` skips it.
  No more aliases or `$PROFILE` edits (GETTING-STARTED A2/A3).
- **Project launcher `.aidlc/aidlc` (+ `aidlc.cmd`).** `init` and `sync` write it into every
  project. Right after cloning, a teammate runs `.aidlc\aidlc join` (cmd/PowerShell) or
  `sh .aidlc/aidlc join`; on a PC without the framework it installs it at the project's version
  and puts `aidlc` on PATH first. The framework URL is written without credentials.
  `.gitattributes` keeps `.aidlc/*.cmd` CRLF. `doctor` warns when a project has no launcher
  (run `aidlc sync`).

## 0.5.0 — roles per person, teammates join, re-running init is safe

**Added: roles, one per person** (`role_mode: off | warn | enforce`, `architects:`; [docs/ROLES.md](docs/ROLES.md))
- **Architect** may change everything. **Developer** may change everything except architecture
  decisions: `adr_dir`, threat models, designs and `aidlc.yaml`. **QA** may change test code
  (`trace_test_globs`) and documents. **Ops** may change CI/CD and deployment files
  (pipelines, Docker, infrastructure as code, Helm/Kubernetes, `deploy/`, `infra/`, ...) and
  documents. Pipeline files stay agent-protected, so Ops edits those by hand. **BA and PM** may
  change documents only.
- The same rules apply to workflows. Architect runs all of them, a developer all but the
  architect's, and BA, QA, PM and Ops their own plus the shared ones.
- Each person's role is stored in their clone's git config (`aidlc.role`), never committed.
  `aidlc join` asks for it, `aidlc join --role <r>` sets it without asking, and the new
  `aidlc role [<r>]` shows or changes it.
- Someone without a role counts as a developer and is reminded to choose one.
- The person who runs `aidlc init` becomes the architect: their git email goes into
  `architects:` and their role is set. Only listed emails can take the architect role; an
  architect adds others by PR.
- Checked at four places:
  - the agent's file edits;
  - shell commands that write files;
  - the workflow named in the prompt (`/x`, `/aidlc:x`, "run the x workflow");
  - the new `role-check.sh` in the pre-commit hook, which skips merges, cherry-picks, reverts
    and rebases.
- In `warn` mode the agent asks and the commit warns; in `enforce` both refuse.
- Each prompt restates the person's role to the agent. `aidlc doctor` reports it.
- `init` asks for `role_mode` in step 6: `enforce` for a new project, `warn` for an existing
  one. A missing key means off, so `aidlc sync` switches nothing on.
- An existing AIDLC pre-commit hook gains the role check when `init` is re-run.


**Added: `aidlc join [dir] [--no-test]`** for a teammate on a project that is already set up. It
sets up this PC only and never changes a project file: switches on the project's git hooks
(`core.hooksPath .githooks`, in the root and every cloned part of a workspace), checks each
agent's config is in the repository and says the agent's one-time step (Gemini and Codex hook
approval), signs the person in to git and the tracker (as `aidlc connect`), and runs the
self-test. A workspace part not cloned yet is named.

**Changed: `aidlc init` on a project that already has an `aidlc.yaml`**
- It says the project is set up and offers **join** (the default), **c** to change the setup, or
  cancel. Without a terminal it re-runs with the project's answers.
- Every question starts from the project's current answers (root, part overlays and workspace
  part repositories), so Enter keeps the setup. Before, it started from the recommendations.
- Answers that differ from the project's are written back to `aidlc.yaml`, one key at a time;
  comments, hand edits and a custom `id_regex` are kept. Switching off a parent also writes what
  hangs on it (QA off -> `trace_mode`, CI changed -> design check and AI review). A combined
  root's `stacks`, `build_cmd`, `test_cmd` and `coverage_cmd` follow its parts. `--dry-run` shows
  each key it would change. Before, an existing `aidlc.yaml` was kept as it was, so a changed
  answer added files that `aidlc.yaml` did not know about.

**Tests:** new `tests/run-join.sh` and `tests/run-roles.sh`.

## 0.4.0 — architect role, enforcement add-ons, board connections

**Added: the Architect role** (`process_arch`, asked in wizard step 5)
- New workflows `write-design` (a technical design per story or epic, from the new
  `design-template.md`), `review-design` (architecture review with a READY / READY_WITH_FIXES /
  NOT_READY verdict) and `tech-stack-decision` (a weighted comparison, a PoC plan and a
  `Proposed` ADR).
- `write-adr` and `threat-model` move from Dev to the Architect process. A project with no
  `process_arch` key keeps them as long as Dev is on, so `aidlc sync` changes nothing for it.
- New read-only `architecture-reviewer` agent; new [architect guide](docs/guides/architect.md).

**Added: enforcement add-ons.** Each has its own key and is **off when the key is missing**, so
`aidlc sync` never switches a new gate on in an existing project. `init` asks for each one.
- **Ready gate** (`ready_gate: on`): the agent may write code only for a story whose Readiness row
  is `ready`, which `review-artifact` sets only on a READY verdict. Honours `gate_mode`.
- **Design check in CI** (`design_mode`, `design-check.sh`): a PR touching `high_risk_paths` must
  add an ADR or threat model, name an existing ADR in a commit or the story, or have a
  `threat-model.md` in the story folder.
- **Coverage gate in CI** (`coverage_mode`, `coverage_min`, `coverage-check.sh`): line coverage,
  summed over every Cobertura, LCOV, JaCoCo and Go report the tests wrote. Every stack gains a
  `coverage_cmd`, which CI's Test step runs instead of `test_cmd`.
- **AI code review in CI** (`ai_review`, `ai_review_agent`, `ai-review.sh`): the `code-reviewer`
  agent runs headless on the PR diff (Claude Code, Codex or Gemini CLI). It runs read-only, with no
  shell, edits or web, and treats the diff as data. It writes `aidlc-ai-review.md`; in `enforce`,
  a BLOCKER finding fails the build. The key is the team's, as a secret CI variable.
- **`aidlc metrics`** `[dir] [--days N] [--board] [--out file]`: a Markdown delivery report.
  - From git: commits naming a work item, AI-co-authored commits, commit types, fix share and
    lead time.
  - From the audit log: guardrail events by kind and the top reasons.
  - From the stories: readiness, reviews, test plans and sign-offs.
  - With `--board`: closed items, merged PRs and open bugs from the tracker, under the person's
    own sign-in.
- **`fix-build`** (Dev): finds the failed pipeline run with `az`, `gh`, `glab` or the MCP tools,
  reads only the failed logs, classifies the failure, reproduces it locally and fixes it on the
  branch. It never weakens a test, a gate or the pipeline.
- `aidlc doctor` gains an "Enforcement add-ons" section.
- All three CI templates gain the design, coverage and AI-review steps.

**Changed**
- Re-running or cancelling a pipeline (`gh run rerun`, `glab ci retry`, `az pipelines run`,
  `az devops invoke --http-method POST`) now asks first. Reading runs and logs passes.

**Board and repository connections** (since 0.3.0)
- **Board and repository connections, per person.**
  - New config keys: `tracker` (`azure` | `github` | `gitlab`) and `connect` (`cli` | `mcp` | `both`).
  - The wizard asks for both, and takes the Azure DevOps organisation and project from the remote.
  - `aidlc connect` checks and fixes one person's setup, with their own account: Git Credential
    Manager, `az` + the azure-devops extension + defaults, `gh`, `glab`, Node for the MCP server,
    and `GITHUB_TOKEN`. `--check` only reports.
- **MCP as an alternative to the CLIs.**
  - With `connect: mcp` or `both`, `init` registers the tracker's MCP server in each agent's
    project config: `.mcp.json` (Claude Code and Copilot), `.cursor/mcp.json`,
    `.gemini/settings.json` and `.codex/config.toml`.
  - The servers: Microsoft's Azure DevOps server, GitHub's hosted server (the person's own
    token from `GITHUB_TOKEN`), and GitLab's built-in server.
  - No secret is written.
- **MCP tool guard.** New `pre-mcp` hook event, under `guard_destructive`.
  - Reads (get, list, search) pass. Changes (create, update, merge, run) ask the person.
    Deletions are refused.
  - Gemini and Codex cannot ask from a hook, so they hand changes to their own tool approval.
  - MCP configs are protected files, so the agent may not add a server.
- `gh` and `glab` commands that change the shared project (`pr create`/`merge`, `issue create`,
  `release create`, `api -X POST` and others) now ask first, as `az` did. `repo delete` is refused.
- New BA workflow **`sync-board`**.
  - Pushes ready stories to Azure Boards, GitHub Issues or GitLab Issues, with their acceptance
    criteria and `FR-n`/`BR-n` tags.
  - Links each to its epic and writes the work-item id back into the story.
  - `sync-board check` reports where the board and the files disagree.
  - It never deletes or closes anything.
- `create-pr`, `raise-bug` and `refine-backlog` use the MCP tools when connected, else the CLI.
- Re-running `init` on a project that already has the hooks adds the new MCP hook. JSON merges now
  keep a team's own hook and permission entries instead of replacing whole lists.
- Fixed: `aidlc connect`, and the wizard without a terminal, no longer exit silently when
  `/dev/tty` cannot be opened.

**Fixed (tests)**
- `run-stacks.sh` expected the old `stacks/<name>.conf` layout. `run-policy.sh` copied the engine
  without the per-agent adapters.

## 0.3.0 — any language, any agent, every role

**Breaking**
- The `aidlc-workflow` plugin is renamed to **`aidlc-dev`**. Update `enabledPlugins` in
  `.claude/settings.json`, or re-run `aidlc init`.
- The artifact templates (story, bug, research) moved from `aidlc-workflow/templates/` to
  `aidlc-core/templates/`.
- `project-template/` is removed. `aidlc init` now generates everything from `templates/` and
  the wizard answers.
- The framework stands on its own, with **no dependency on aaid/aaidlc**. Commands no longer
  call `aaid` or `/aaid-*`, and no longer assume `aaid_artifacts/`. Paths and commands come from
  `aidlc.yaml`.

**Added**
- **Multi-agent dispatcher** `aidlc-hook.sh <agent> <event>`. One engine serves Claude Code,
  Gemini CLI, OpenAI Codex, Cursor and GitHub Copilot through thin adapters that normalise each
  payload and translate each decision. A `.ps1` shim covers Windows hosts that run PowerShell.
  Duplicate invocations are deduped (Cursor and the Copilot CLI also load Claude hooks).
- **Tier-2 agent support** through a universal `AGENTS.md`. Any agent that reads it gets the
  context and the workflow index, and pre-commit plus CI enforce the rules.
- **Stack registry** `stacks/<name>/stack.conf`, covering dotnet, java, kotlin, node, python, go,
  rust, php, ruby, swift, dart, cpp, scala, elixir, sql and generic. It supplies detection,
  extensions, build, test, format and lint commands, dependency scanning, extra security rules
  and default standard files. `code-standard.sh` replaces the hard-coded dotnet/prettier/eslint
  checks in the quality gate, pre-commit and CI.
- **Guardrail wizard.** `aidlc init` asks about stacks, agents, ID scheme, layout and every
  guardrail one by one, and records the answers as `guard_*` / `hook_*` switches in
  `aidlc.yaml`. `--yes` takes the recommended defaults.
- `AIDLC_LOCKED_GUARDS` lets the platform team lock guardrails on org-wide, whatever a
  project's `aidlc.yaml` says.
- **Project structures:** *single* (planning and code in one repo), *combined monorepo*
  (`backend/` + `frontend/` in one repo, with layered per-part `aidlc.yaml`, nested `AGENTS.md`
  and per-part code-standard sections) and *combined workspace* (the DataPlane model: a
  planning repo at the root, each part its own repo). `aidlc.yaml` files are now layered: the
  nearest file wins, key by key.
- **Seven-step wizard in SDLC order:** project, AI agents, BA, QA, Dev (+ PM, Ops), guardrails,
  standards. Every "yes" generates editable defaults. Nothing is written before the summary is
  confirmed.
- **Self-test after init** (`aidlc selftest`, skip with `--no-test` / `--no`). It proves each
  selected agent's guardrails answer in that agent's own payload format, and times them.
- **Org-wide locking for every agent:** `aidlc policy` (or the wizard's org-wide question)
  writes a machine policy file (`/etc/imark-aidlc/policy.yaml`, `%ProgramData%\imark-aidlc\policy.yaml`)
  that every engine obeys, plus org-level hook configs for Claude, Gemini, Codex, Cursor and the
  Copilot CLI. These run through `aidlc-org-hook.sh`, which steps aside where a project has its
  own hooks.
- **Component layout and lightweight install.**
  - The framework is split into components: `engine/`, `context/`, `agents/<name>/`,
    `stacks/<name>/`, `processes/<name>/`, `standards/` and `ci/<provider>/`.
  - `install.sh` / `install.ps1` make a sparse clone of the core: the CLI, the engine and the
    stack index.
  - `aidlc init` fetches only the components a project chooses.
- **Projects receive only what they chose.**
  - A Claude-only project gets `CLAUDE.md` and no `AGENTS.md`.
  - Only the selected agents' adapters are installed. The dispatcher's per-agent output moved to
    `agents/<name>/adapter.sh`.
  - Only the selected stacks are installed.
  - Only the scripts of the guardrails, standards and processes that are switched on are
    installed. `aidlc sync` re-applies the list, and `doctor` flags a guardrail that is switched
    on but has no script.
  - The Windows `.ps1` shim is installed only with Codex or Copilot.
- **Multi-stack projects.** One project with two stacks (for example ASP.NET with an Angular
  `ClientApp/`) is set up as `fullstack`. Build and test commands run each stack from its own
  folder (`dotnet build && (cd ClientApp && npm ci && npm run build)`), CI uses the same commands,
  and each stack's formatter/linter configs go next to that stack. A monorepo (`backend/` +
  `frontend/`) gets per-part overlays as before.
- A repo that already has an `AGENTS.md` keeps using it, even when Claude is the only agent:
  the AIDLC section is appended there and `CLAUDE.md` imports it.
- `aidlc index` regenerates `stacks/index.txt` (detection without downloading every stack).
- Default repository: `https://github.com/siddhartha1998/aidlc-framework.git`.
- **Planning, end to end:**
  - `import-sources`: the BA's typed brief and attachments become numbered sources (`SRC-n`)
    through `extract-text.sh`. It handles Word, Excel, PowerPoint, PDF, HTML, e-mail and meeting
    transcripts with no extra installs, and images and legacy formats are flagged for the agent
    to read.
  - `write-brd`: generates the BRD (objectives `BO-n`, stakeholders, scope, business requirements
    `BR-n`, rules, constraints, risks) from those sources. It drafts first, then asks only what
    blocks a Must requirement.
  - `write-prd` now works from the BRD. It produces `FR-n` and `NFR-n`, each tracing to a `BR-n`.
  - Every requirement cites its source.
  - `trace-check.sh --plan` checks the chain: every BR covered by an FR, every requirement
    sourced, every story naming a real FR, and every Must FR in the backlog. It is wired into
    write-brd, write-prd, refine-backlog and review-artifact.
  - Stories now trace to `FR-n`. The chain is source → BR → FR → AC → TC → test code.
- **Fast hooks:** harmless commands, non-code edits, unchanged prompt context and edit-free
  stops are answered without starting guardrail processes. Pre-commit skips linters for
  docs-only commits. The bash-guard suite is replayed through the dispatcher to prove the fast
  paths change no decision.
- **Generated standards:**
  - `docs/standards/GIT-STANDARD.md`, with `.githooks/commit-msg` enforcing Conventional
    Commits plus the work-item ID
  - `CODE-STANDARD.md`, with one section per selected stack and default formatter/linter configs
  - `SECURITY-STANDARD.md`
  - a PR template
  - CI for Azure Pipelines, GitHub Actions or GitLab CI
- **Role plugins**, all agent-neutral, vendored to `.aidlc/workflows/`, with per-agent wrappers:
  - `aidlc-core`: aidlc, remember, review-artifact
  - `aidlc-ba`: write-prd, write-story, refine-backlog, requirements-from-code
  - `aidlc-qa`: test-plan, automate-tests, trace-check, raise-bug, qa-signoff
  - `aidlc-pm`: sprint-plan, standup, sprint-review, status-report
  - `aidlc-ops`: release-plan, go-live-check, incident
  - `aidlc-dev` adds: implement, debug, write-adr, threat-model
- **`trace-check.sh`** walks the chain AC → TC in the test plan → test code tagged `<ID>:AC-n` /
  `<ID>:TC-n`. It runs in QA workflows, `story-complete` and CI (`trace_mode: off | warn | enforce`).
- New artifact templates: PRD, ADR, threat model, test plan, artifact review, feature
  document, sprint, release, incident and project memory.
- Docs: `SDLC-PHASES.md` (phases, roles, Definition of Ready and Done, traceability, shared
  vocabulary), `ARCHITECTURE.md`, `ADOPTION.md`, `CONFIGURATION.md`, `AGENTS.md`, and one guide
  per role.

**Concepts taken from aaidlc** (re-implemented, not depended on):
- the `AC-n` Given/When/Then format, machine-checkable
- the AC → TC traceability table
- gate thresholds held as data
- dated exemptions
- READY / READY_WITH_FIXES / NOT_READY verdicts
- BLOCKER / MAJOR / MINOR / NIT severities
- append-only, dated project memory
- reverse-engineering requirements from existing code

## 0.2.0

- `bin/aidlc`: `init` (stack, layout and ID-scheme detection; new vs existing mode), `doctor` and
  `sync`. `init` never overwrites; it writes `.aidlc-proposed` files where it cannot merge.
- `aidlc.yaml` per-project configuration, read by every hook through `aidlc-config.sh`, with no
  hard-coded DataPlane paths. `gate_mode: observe | warn | enforce` lets an existing project
  adopt the gates gradually; `.git/aidlc-audit.log` records what the gates did or would have done.
- `security-check.sh` is vendored to `.aidlc/` so pre-commit and CI run the same rules as the agent.
- Test suites: bash-guard (60 cases + 6 workspace), intent-guard (33), configuration (22) and the installer.

## 0.1.0

- Extracted from the FewaTmsV3/DataPlane pilot, where the hooks were built and tested:
  - destructive-command guard and intent guard
  - task-description (story) gate and prompt gate
  - edit tracking and the feature-document Stop gate
  - security check at four fixed points and the quality gate
- Published as a Claude Code plugin marketplace (`aidlc-guardrails`, `aidlc-workflow`) with
  `policy/managed-settings.json` and reusable Azure Pipelines steps.
