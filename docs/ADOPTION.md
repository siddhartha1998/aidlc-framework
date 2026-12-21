# Adopting imark-aidlc in a project

This page covers new and existing projects, single repositories and multi-repo workspaces, in
any language and with any AI coding agent. The process it installs is described in
[SDLC-PHASES.md](SDLC-PHASES.md), and the mechanism in [ARCHITECTURE.md](ARCHITECTURE.md).

**Never stop feature delivery to adopt the framework.** On an existing project, the next story
goes through the flow. Code that already exists does not get back-filled.

---

## 1. Before you start

| Need | Why |
|---|---|
| `git` | the engine reads branches, staged files and history |
| a POSIX `sh` | the engine is POSIX `sh`. On Windows, install **Git for Windows**: Claude Code uses its Git Bash, and `sh` must be on `PATH` for Cursor and Gemini (installer option *"Git and optional Unix tools from the Command Prompt"*). Codex and Copilot use the generated `.aidlc/hooks/aidlc-hook.ps1` shim, which finds Git's `sh.exe` itself |
| python **or** node (optional) | used only to merge JSON into an existing agent config. Without either, `init` writes a `.aidlc-proposed` file for you to merge by hand |
| the stack's own tools (optional) | `dotnet format`, `ruff`, `prettier`, `gofmt`, … If one is missing, its check is skipped with a note, and CI still runs it |

Clone this framework somewhere every developer can reach, pinned to a release tag:

```sh
git clone --depth 1 --branch v0.10.0 --sparse https://github.com/siddhartha1998/aidlc-framework.git ~/.aidlc && git -C ~/.aidlc sparse-checkout set bin engine context stacks/common
```

## 2. New project (greenfield)

```sh
git init my-service && cd my-service          # single or monorepo: init needs a git repository
sh ~/.aidlc/bin/aidlc init .
```

### Project structures

| Structure | What it looks like | What `init` generates |
|---|---|---|
| **single** | one repo: the backend **or** the frontend (or a small full-stack app). Its **planning and its code live together** in this repo | everything in that repo: stories in `docs/work/`, planning in `docs/planning/`, code alongside |
| **combined / monorepo** | one git repo with a folder per part: `backend/`, `frontend/` | the shared setup at the root (engine, agent hooks, planning, standards, CI that builds every part); per part a small layered `aidlc.yaml` (stacks, build/test), a nested `AGENTS.md` and that stack's linter configs |
| **combined / workspace** | the DataPlane model: the root is a **planning repo** (BA/QA work there), and each part is its own git repo inside it | the planning repo gets the BA/QA/PM setup and the shared standards; **each part** gets its own engine, agent hooks, git hooks, CI and code standard, with `planning_root: ..` so its stories come from the planning repo |

**Multi-stack projects** (for example a .NET backend with an Angular frontend) are supported in
every structure:

| Layout | Example | What `init` does |
|---|---|---|
| one project, two stacks | an ASP.NET app with its Angular app in `ClientApp/` | *single*, role `fullstack`, `stacks: dotnet node`; build/test run each stack in its own folder (`dotnet build && (cd ClientApp && npm ci && npm run build)`); Angular's lint/format configs go into `ClientApp/`; CODE-STANDARD gets a .NET and a TypeScript section |
| monorepo | `backend/` (.NET) and `frontend/` (Angular) in one repo | *combined / monorepo*: a layered `aidlc.yaml`, nested agent context and tool configs per part; CI builds each part; CODE-STANDARD has a section per part |
| separate repos under a planning folder | the DataPlane model | *combined / workspace*: each part repo gets its own stack setup |

In all three, the code standard runs each stack's formatter and linter from that stack's own
folder, on only the files of that stack that changed.

A **separate planning repo exists only in the workspace structure**: the root folder, used by the
BA and QA team, with one or more project repos inside it. A single repo and a monorepo are never
"planning only"; they hold planning and code together.

`init` detects the structure: two or more sub-folders with their own stacks and no stack at the
root suggest *combined*; parts with their own `.git` (or an `aaid_artifacts/` folder) suggest
*workspace*. You confirm or correct every guess.

### The wizard: seven steps, in SDLC order

Every step asks first. **Every "yes" generates default files** — templates, configs, hooks,
documents — that the team then edits to fit the project; they are yours from then on. Enter
accepts the recommendation. Nothing is written until you confirm the summary at the end.

| Step | Asks | A "yes" generates | Recorded as |
|---|---|---|---|
| **1. Project** | name; structure (single / combined); for single: stacks, frameworks, backend/frontend role; for combined: layout (monorepo / workspace), the parts (`backend=backend frontend=frontend`), stacks and frameworks per part, `git init` for parts without a repo; work-item ids; **tracker** (azure / github / gitlab, detected from the remote) and, for Azure, org/project (from the remote); default branch | `aidlc.yaml` (root and per part), the vendored engine `.aidlc/`, `AGENTS.md` (+ nested per part) | `structure`, `layout`, `parts`, `part_role`, `stacks`, `frameworks`, `id_regex`, `tracker`, `ado_*`, `gitlab_url`, `default_branch` |
| **2. AI agents** | which agents (claude gemini codex cursor copilot); **org-wide policy files for these agents?** (locks, framework path on machines); **how agents reach the tracker**: `cli` (az / gh / glab), `mcp`, `both` | each agent's hook config and workflow commands (`.claude/`, `.gemini/`, `.codex/`, `.cursor/`, `.github/hooks` + `.github/prompts`), `CLAUDE.md`; with `mcp`/`both`: the tracker MCP server in `.mcp.json`, `.cursor/mcp.json`, `.gemini/settings.json`, `.codex/config.toml`; with org-wide: `aidlc-org-policy/` (§4a) | `agents`, `connect` |
| **3. BA process** | set it up?; P1 minimum acceptance criteria | BRD, PRD, story, review, research templates; planning, sources and work folders; BA workflows (import-sources, write-brd, write-prd, write-story, refine-backlog, requirements-from-code) | `process_ba`, `p1_min_acs` |
| **4. QA process** | set it up?; trace check off / warn / enforce; end-to-end test command | test-plan and bug templates; QA workflows (test-plan, automate-tests, trace-check, raise-bug, qa-signoff); the trace check in CI | `process_qa`, `trace_mode`, `e2e_cmd` |
| **5. Dev process** | set it up?; **coverage gate** off / warn / enforce and its floor; build, test and test-with-coverage command per part; a document per feature?; then **Architect** process?; **PM** process?; **Release/Ops** process? | feature-doc template; dev workflows (incl. `fix-build`) and the code/security reviewer agents; Architect workflows (write-design, review-design, tech-stack-decision, write-adr, threat-model) + the architecture reviewer + design, ADR and threat-model templates; PM workflows + sprint template; Ops workflows + release and incident templates | `process_dev`, `coverage_mode`, `coverage_min`, `build_cmd`, `test_cmd`, `coverage_cmd`, `feature_source_pattern`, `process_arch`, `process_pm`, `process_ops` |
| **6. Guardrails** | each one, separately: destructive-command guard; intent guard; no criteria → no AI code; **ready gate** (code only for a story reviewed READY); rules restated per prompt; feature doc before the turn ends (only with feature docs); security check after each edit; code + security standard at turn end; gate mode (observe / warn / enforce) | the hook entries that run them (already in each agent's config; a guardrail switched off is skipped by the dispatcher) | `guard_*`, `ready_gate`, `gate_mode` |
| **7. Standards** | git standard?; code standard?; security standard?; pre-commit hook?; CI provider; with CI: **design check** and **AI code review** (off / warn / enforce) and the reviewer CLI | `docs/standards/GIT-STANDARD.md` + commit-msg hook + PR template; `CODE-STANDARD.md` with a section **per stack and per part** + `.editorconfig` + each stack's linter/formatter configs; `SECURITY-STANDARD.md` + `.aidlc/security-rules.txt`; `.githooks/pre-commit` running only the adopted standards; the CI pipeline with the design, coverage and AI-review steps | `standard_git`, `standard_code`, `standard_security`, `hook_pre_commit`, `hook_commit_msg`, `ci_provider`, `design_mode`, `ai_review`, `ai_review_agent` |

`guard_protected` is not asked: the agent may never edit its own guardrails (`.aidlc/`, hook
configs, CI files, `aidlc.yaml`) whenever any other guardrail is on.

Non-interactive use takes the recommended answers, or answers given as flags:

```sh
sh ~/.aidlc/bin/aidlc init . --yes
sh ~/.aidlc/bin/aidlc init . --yes --structure single --role backend --stack python --agents claude,codex --ids jira --ci github
sh ~/.aidlc/bin/aidlc init . --yes --structure combined --layout monorepo --parts api=backend,web=frontend
sh ~/.aidlc/bin/aidlc init . --dry-run          # show what would be written
sh ~/.aidlc/bin/aidlc init . --no-test          # skip the self-test (also: --no)
sh ~/.aidlc/bin/aidlc init . --org-policy       # also write the org-wide policy files
```

**The self-test runs automatically** at the end of `init`. For every selected agent it sends that
agent's own hook payloads through the installed engine and checks that a force push is
refused, a build command passes, and an edit to `aidlc.yaml` is refused. It also checks that the
commit-msg hook rejects a bad message. Each answer is timed. Skip it with `--no-test` (or
`--no`); run it any time with `aidlc selftest <dir>`.

Then:
1. Read `git status` (in each repo, for a workspace). Nothing was committed or pushed.
2. Edit the generated defaults: `AGENTS.md` (*What this is*, your non-negotiable rules), the
   nested `AGENTS.md` per part, `docs/standards/*.md`, `aidlc.yaml`.
3. Run `sh ~/.aidlc/bin/aidlc doctor .` until it reports `0 failing`. For a combined
   project it checks the root and every part.
4. Commit everything, including the agent hook configs (`.claude/`, `.gemini/`, `.codex/`,
   `.cursor/`, `.github/hooks/`). They are part of the project.
5. Set up branch policy (§6). Every developer runs `git config core.hooksPath .githooks` once
   per clone. `doctor` reminds them.
6. BA: run `write-brd` with your brief or attachments, then `write-prd`, then `refine-backlog`. You are in phase 1.

## 3. Existing project (brownfield)

```sh
cd existing-service
sh ~/.aidlc/bin/aidlc init .
```

It is the same wizard. The differences:
- It detects history, so `gate_mode` defaults to **`observe`**. The process gates log what they
  *would* have blocked and block nothing. Security and code standards still apply.
- If the repo already has a `CLAUDE.md` or `AGENTS.md`, it is kept. `init` appends an
  `## imark-aidlc` section with the workflow index, or writes `AGENTS.md.aidlc-proposed` if it
  cannot. An existing `AGENTS.md` stays the shared context even in a Claude-only project:
  `CLAUDE.md` gets an `@AGENTS.md` import instead of a second copy of the rules.
- An existing pipeline is not edited. You get `azure-pipelines.aidlc-proposed.yml` (or the
  GitHub or GitLab equivalent) to merge by hand.
- An existing `.githooks/pre-commit` gets the security and code standard lines inserted before
  its `exit`. Review that diff.
- An existing `.editorconfig` or linter config is kept. The CODE-STANDARD document then
  describes *your* config, not the default.

Week one, for the tech lead:
1. Run the `requirements-from-code` workflow. It writes a baseline `prd.md` and a feature map
   from the code, and the BA corrects it. The point is to have something to trace new stories
   to; it is not a specification of the past.
2. Run `write-adr` for the three to five decisions everyone already relies on (tenancy, auth,
   data access, …), with status *Accepted, recorded retrospectively*.
3. Seed `docs/memory.md` with the traps the team already knows, using the `remember` workflow.
   Run `map-codebase` once, so agents read `docs/codemap.md` instead of exploring the code in every session.
4. Run `doctor` and fix every `FAIL`. Treat `secrets in tracked config` as an incident: rotate
   first, then move the secret.

### Rolling the gates out: observe → warn → enforce

| Sprint | `gate_mode` | What happens | What you do |
|---|---|---|---|
| 1 | `observe` | process gates write `would-deny` / `would-block-stop` lines to `.git/aidlc-audit.log` and block nothing | at the retro, read the log on two or three machines |
| 2 | `warn` | process gates ask the developer to approve, with the reason | count how often people approve past them, and why |
| 3+ | `enforce` | process gates refuse | keep the exemption path (§5) for genuine hotfixes |

The CI add-ons roll out the same way, each on its own key: `work_item_mode`, `design_mode`, `coverage_mode` and
`ai_review` start at `warn` in an existing project. Raise each to `enforce` once its warnings
are rare. For the AI review, first add the team's API key as a secret CI variable
(`ANTHROPIC_API_KEY`, `OPENAI_API_KEY` or `GEMINI_API_KEY`). `aidlc metrics` turns the audit log
and git history into numbers for the retro.

The audit log looks like this (tab-separated: time, mode, event):

```
2026-12-04T10:12:44  observe  would-deny: Blocked by the task-description gate: no description for PAY-41 (type Story).
2026-12-04T10:40:02  observe  would-block-stop: You changed feature source this turn and its document is older than the code.
2026-12-04T11:05:17  enforce  deny-protected: /repo/.aidlc/hooks/story-gate.sh
```

Read it for patterns, not individual lines:
- **Many `no description` lines** mean stories are not written before work starts. Fix this in
  backlog refinement, not by loosening the gate.
- **Many denies on one path** mean `source_extensions` or `protected_paths` is wrong for this
  repo. Fix it in `aidlc.yaml`.
- **Any `deny-protected`** means the agent tried to edit its own guardrails. Find out what it
  was asked to do.

`doctor` prints the number of `would-` events so far. Raise `gate_mode` with a reviewed PR to
`aidlc.yaml`; the agent cannot edit that file.

## 4. Per-agent setup notes

| Agent | One-time step per developer | Notes |
|---|---|---|
| **Claude Code** | none: `.claude/settings.json` is read on start | The reviewer subagents are in `.claude/agents/`. |
| **Antigravity CLI** (`agy`) | trust the project folder if asked | Hooks in `.agents/hooks.json`, workflows as skills (`/<name>`), MCP in `.agents/mcp_config.json`. Replaced Gemini CLI on 2026-06-18 and never loads `.gemini/settings.json` hooks. On Windows hooks run through `cmd.exe`, so `sh` must be on `PATH`. A hook that crashes or times out lets the action through, so pre-commit and CI matter more here. |
| **Gemini CLI** (legacy) | approve the project hooks when prompted | Gemini fingerprints project hooks, so any change to a hook command shows as a new, untrusted hook until approved. Use `/hooks panel` to see them. `AGENTS.md` is loaded through `context.fileName` in `.gemini/settings.json`. |
| **OpenAI Codex** | **trust the project**, then review and trust the hooks with `/hooks` | Project hooks in `.codex/hooks.json` load only in trusted projects, and are re-trusted whenever their hash changes. Edits arrive as `apply_patch`; the dispatcher checks every file in the patch. Codex has no "ask", so anything that needs approval is refused, with instructions to run it yourself. |
| **Cursor** | none | Cursor also loads Claude Code hooks from `.claude/settings.json` (*Include third-party plugins, skills and other configs*, on by default). If both Claude and Cursor are selected, the dispatcher dedupes the double invocation. On Windows, Cursor runs hooks through PowerShell, so `sh` must be on `PATH`. |
| **GitHub Copilot** | none for the CLI | The cloud agent uses `.github/hooks/aidlc.json` **only from the default branch**, so merge it there first. The cloud agent turns "ask" into "deny". The prompt hook cannot block or add context in Copilot, so the intent guard does not run there; CI still binds. The Copilot CLI also reads `.claude/settings.json`, and dedupe handles that. |
| **Tier-2 agents** | point the agent at `AGENTS.md` if it does not read it automatically | There is no in-agent enforcement. pre-commit and CI are the gates, so make sure `core.hooksPath` is set. |

On **Windows**, the `.ps1` shim locates `sh.exe` from `git` on `PATH`
(`…\Git\cmd\git.exe` → `…\Git\bin\sh.exe`). If `doctor` reports `sh not found`, reinstall Git
for Windows with the Unix tools option, or add `C:\Program Files\Git\bin` to `PATH`.

## 4a. Org-wide locking (every machine, every agent, every project)

A project's `aidlc.yaml` can switch guardrails off. For guardrails the organisation must
**never** lose, the platform team deploys machine-level files that no project or agent can
change. Generate them from the wizard (step 2, "org-wide policy files?", or `--org-policy`), or
directly:

```sh
sh ~/.aidlc/bin/aidlc policy ./org-policy --agents claude,codex,cursor \
   --lock "guard_destructive guard_protected guard_security_edit" --min-gate enforce \
   --home /opt/imark-aidlc
```

| Generated | Deployed to | What it does |
|---|---|---|
| `imark-aidlc/policy.yaml` | `/etc/imark-aidlc/policy.yaml` · Windows `C:\ProgramData\imark-aidlc\policy.yaml` | **The lock.** Every engine reads it on every check, whichever agent calls and whatever `aidlc.yaml` says: `locked_guards` stay on, and `gate_mode`/`security_mode` are raised to their minimum. |
| `claude/managed-settings.json` | Claude Code managed settings | org hooks + deny rules (read `.env`, force push, `--no-verify`, …) |
| `antigravity/hooks.json` | each user's `~/.gemini/config/hooks.json` | org hooks (user-level: they fail open; Antigravity's organization-required hooks fail closed) |
| `gemini/settings.json` | Gemini CLI **system** settings (legacy) | org hooks |
| `codex/hooks.json` | `/etc/codex/hooks.json` · `%ProgramData%\OpenAI\Codex\hooks.json` | org hooks (load in every project, trusted or not) |
| `cursor/hooks.json` | Cursor **enterprise** hooks | org hooks |
| `copilot/aidlc.json` | each user's `~/.copilot/hooks/` | org hooks for the Copilot CLI |
| `README.md` | — | exact paths per OS, and how to verify a machine |

The org hooks call `aidlc-org-hook.sh`, from the framework installed on each machine
(`--home`). In a project that registers its own AIDLC hooks for that agent it **steps aside**,
so nothing runs twice. The machine lock still applies there, because the project's engine reads
the same policy file. In any other project, including one that never ran `init`, it runs the
guardrails itself. `aidlc doctor` shows the machine policy and its locks.

## 5. Exemptions: the one escape hatch

For a hotfix, a build break or a throwaway spike, **a person** (never the agent) writes
`.aaid-story` at the repo root. Line 1 is the reason; line 2 is an expiry date:

```
Hotfix for prod login outage, INC-4471
expires: 2026-12-06
```

Every process gate stands down until the expiry date. An undated or expired exemption is
ignored, and the agent is told why. The file is git-ignored, and CI fails a PR that commits
it. Security and code standards are **not** exempted.

## 6. Branch policy (fixed point 4 is only binding if CI is required)

| | Azure DevOps | GitHub | GitLab |
|---|---|---|---|
| Required build | Branch policy → Build validation → the AIDLC pipeline, *Required* | Branch protection / ruleset → Require status checks → `aidlc` | Protected branch + *Pipelines must succeed* |
| ≥1 human reviewer | Minimum number of reviewers: 1, **Reset votes on new pushes** | Require a pull request + 1 approval, **Dismiss stale approvals** | Approval rules: 1, *Remove approvals on new commits* |
| Linked work item | Check for linked work items: *Required*, plus the AIDLC work-item check (`work_item_mode`) | the AIDLC work-item check as a required status check | the `aidlc:work-item` job (pipelines must succeed) |
| Architecture decisions and guardrail files reviewed by architects | Automatically included reviewers, path filter `/.aidlc/*;/aidlc.yaml;/docs/adr/*;*/design.md;*threat-model*.md;/.githooks/*;/.claude/*;/.gemini/*;/.codex/*;/.cursor/*;/.github/hooks/*;/azure-pipelines*.yml` | `CODEOWNERS` (written by `aidlc init` from `architects:`) + *Require review from Code Owners* | `CODEOWNERS` (written by `aidlc init`) + *Code owner approval* |
| `high_risk_paths` | the same mechanism with the security reviewers | `CODEOWNERS` | `CODEOWNERS` |
| No force push / deletion | default | ruleset: block force pushes and deletions | protected branch: *Allowed to force push: off* |

## 7. Migrating

**From local hook copies** (DataPlane before v0.2, where `.claude/hooks/*.sh` is registered in
`.claude/settings.json`):
1. Run `aidlc init`. `doctor` will then report the local registrations *and* the new ones.
2. Remove the old `.claude/hooks/...` entries from `.claude/settings.json` by hand, then delete
   `.claude/hooks/`.
3. Move any local edits to the old scripts into `aidlc.yaml` keys. If no key fits, raise it
   against the framework rather than keeping a fork.

**From aaid / aaidlc** (DataPlane's `aaid_artifacts/`, `.aaid/`, `/aaid-*` commands):
- Keep the paths. In the planning workspace, set `work_dir: aaid_artifacts/implementation`,
  `templates_dir: aaid_artifacts/templates` and `planning_dir: aaid_artifacts/planning`, and
  set `memory_file: .aaid/memory.md`. Nothing needs to move.
- Story, bug and research files already use the section layout the gates read (`## 3.
  Acceptance criteria`, `- **AC-n**:`), so they work unchanged.
- Status: Azure DevOps becomes the single tracker. Stop updating `.aaid/state.json`. Leave it in
  history and remove it once the team stops reading it.
- Commands map like this:

| aaid | imark-aidlc |
|---|---|
| `/aaid-write-story` | `write-story` |
| `/aaid-test-plan` | `test-plan` |
| `/aaid-review` | `review-artifact` |
| `/aaid-dev-story` | `implement` |
| `/aaid-review-code` | the `code-reviewer` agent (inside `story-complete`) |
| `/aaid-threat-model` | `threat-model` |
| `/aaid-migrate` | `requirements-from-code` |
| `/aaid-remember` | `remember` |
| `/aaid-sprint-plan` | `sprint-plan` |
| `/aaid-status` / `/aaid-daily-standup` | `standup` / `status-report` |

  Uninstall aaid's generated commands once the team has switched (`.claude/commands/aaid-*.md`).
  They write to paths this framework does not use.

## 8. Upgrading and uninstalling

**Upgrade:**

```sh
git -C ~/.aidlc fetch --depth 1 origin v0.3.1 && git -C ~/.aidlc checkout -q FETCH_HEAD
sh ~/.aidlc/bin/aidlc sync <repo>
sh ~/.aidlc/bin/aidlc doctor <repo>
```

`sync` replaces only the vendored files in `.aidlc/` and records their hashes in
`.aidlc/VERSION`. It never touches `aidlc.yaml`, your standards documents or the agent configs.
Read the CHANGELOG for anything that needs a manual step.

**Uninstall** (by a person, in one reviewed PR):
- Delete `.aidlc/`, `aidlc.yaml` and `.githooks/`.
- Run `git config --unset core.hooksPath` in each clone.
- Remove the AIDLC entries from each agent config (`.claude/settings.json` hooks,
  `.gemini/settings.json` hooks, `.codex/hooks.json`, `.cursor/hooks.json`,
  `.github/hooks/aidlc.json`).
- Remove the AIDLC steps from the pipeline and the branch-policy entries.
- Keep `docs/`. The stories, ADRs, test plans and standards are your project's records, not
  the framework's.
