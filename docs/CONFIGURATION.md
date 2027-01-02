# Configuration reference — `aidlc.yaml`

Each repository's settings live in one file, `aidlc.yaml`, at the repository root. `aidlc init`
writes it from the wizard answers, and every hook, workflow, git hook and CI step reads it.

- **Format:** flat `key: value` lines and `#` comments. There is no nesting, no lists in
  brackets and no anchors, so POSIX `sh` can read it with no `yq`, `jq`, node or python.
  Lists are space-separated.
- **Lookup, layered:** hooks read **every** `aidlc.yaml` from the filesystem root down to the
  file being edited, outer first, so the nearest file wins key by key. A combined project keeps
  the shared settings (agents, guardrails, ids, planning) at the root and only what differs per
  part (`stacks`, `build_cmd`, `test_cmd`, `source_extensions`, …) in `backend/aidlc.yaml` and
  `frontend/aidlc.yaml`. `planning_root` resolves against the file that sets it. A key missing
  everywhere takes the default shown below.
- **Protection:** the agent cannot edit `aidlc.yaml`; it is a guardrail file. People change it
  by PR, reviewed by Platform (see branch policy in [ADOPTION.md](ADOPTION.md)).
- **Defaults are safe:** a guardrail key missing from an older file means **on**, never off.

Loader: `.aidlc/hooks/aidlc-config.sh` (`aidlc_load`). Variables are exported as `AIDLC_<KEY>`.

---

## 1. Modes

| Key | Values | Default | Read by | Meaning |
|---|---|---|---|---|
| `gate_mode` | `observe` · `warn` · `enforce` | `enforce` (`init` writes `observe` for an existing repo) | story-gate, bash-guard (story part), doc-stop-gate | **Process** gates only. `observe` logs to `.git/aidlc-audit.log`; `warn` asks the developer; `enforce` refuses. Protected-file and destructive-command guards always enforce. |
| `security_mode` | `warn` · `enforce` | `enforce` | security-check (fixed points 1–2), quality-gate | `warn` reports findings without blocking the agent. Pre-commit and CI always enforce. |
| `trace_mode` | `off` · `warn` · `enforce` | `warn` | trace-check, CI | AC → test case → test code. `enforce` fails the PR on any gap. |
| `role_mode` | `off` · `warn` · `enforce` | `off` when missing (`init` writes `enforce` for a new repo, `warn` for an existing one) | aidlc-hook (edits, prompts), bash-guard, role-check (pre-commit and CI) | Per-person roles, chosen with `aidlc join` / `aidlc role` (git config `aidlc.role`, never committed). Architect: everything; dev: all but ADRs, designs, threat models, `aidlc.yaml`; qa: test code and documents; ops: CI/CD and deployment files and documents; ba, pm: documents only. [ROLES.md](ROLES.md) |
| `context_mode` | `compact` · `full` | `compact` | aidlc-hook (prompts) | Token economy. `compact`: the prompt guidance (issue gate, role, next steps) is given in full once per session, then only its headline lines while it is unchanged, and in full again when it changes, on every 8th repeat and in a new session. Paths inside the project are relative. `full`: in full every time. Either way it is given only for a prompt that asks for a code change or runs a workflow. The hard gates do not depend on it. |
| `architects` | git emails | the email of whoever ran `aidlc init` | the same | Who may take the architect role. Add people by PR. |
| `ready_gate` | `on` · `off` | `off` when missing (`init` writes `on` with the BA process) | story-gate | Code only for a story whose **Readiness** row is `ready`, which `/review-artifact` sets only on a READY verdict. Honours `gate_mode`. |
| `plan_gate` | `off` · `observe` · `warn` · `enforce` | `observe` when missing (`init` writes the `gate_mode` answer: `enforce` new, `observe` existing) | story-gate, prompt-gate, aidlc-hook (prompts), work-item-check, CI | The **implementation-plan gate**. Before writing code for a story, task, sub-task or bug, the agent writes `<work_dir>/<ID>/plan.md` (`/plan-change`): at least two options, each with its performance and scalability, the chosen approach, the files to change and the tests. The developer refines it in chat and approves it by typing `approve plan`. The prompt hook (never the agent) stamps **Plan approved by** and **Plan fingerprint** into the plan and records the approval in `.git/aidlc-plans/<ID>`. Code edits are refused until then, and afterwards are allowed only in the files section 4 lists. Any change to the plan withdraws the approval. CI checks that a pull request with code has an approved plan, unchanged since approval (a problem in `enforce`, a note otherwise). Needs `guard_story`. A developer's code and unit tests both wait for the plan. Test code written by QA (`aidlc role qa`) is not part of the plan and is allowed at any time. Research spikes, improvements and dated `.aaid-story` exemptions need no plan. Only a developer or architect approves when `role_mode` is on. |
| `work_item_mode` | `off` · `warn` · `enforce` | `off` when missing (`init`: `enforce` new, `warn` existing) | work-item-check, CI | Every PR: the branch is `<type>/<ID>-<slug>` (improvements such as `chore/` may omit the id; `main`, `develop`, `release/*` and dependency bots are not checked); its story or bug exists, a story with written acceptance criteria; every commit follows the commit standard; and when code changed, **Developer review** and **Reviewed by** in the Implementation record are filled in. The agent is refused writing those two fields. Stories in a separate planning repo: check it out next to the service repo in CI, or only the branch and commits are checked. |
| `design_mode` | `off` · `warn` · `enforce` | `off` when missing (`init`: `enforce` new, `warn` existing) | design-check, CI | A PR touching `high_risk_paths` must add an ADR or threat model, or name an existing ADR (`ADR-0007`) in a commit message or the branch's story, or have `threat-model.md` in the story folder. |
| `coverage_mode` | `off` · `warn` · `enforce` | `off` when missing (`init`: `enforce` new, `warn` existing) | coverage-check, CI | Line coverage summed over every Cobertura, LCOV, JaCoCo and Go report the tests wrote. `enforce` also fails when no report exists. |
| `coverage_min` | `0`–`100` | `80` | coverage-check | The line-coverage floor in percent. |
| `ai_review` | `off` · `warn` · `enforce` | `off` when missing (`init` writes `warn`) | ai-review, CI | The `code-reviewer` agent runs headless on the PR diff and writes `aidlc-ai-review.md`; `enforce` fails on any BLOCKER finding, a missing key or an unreadable review. Needs the team's API key as a **secret** CI variable: `ANTHROPIC_API_KEY`, `OPENAI_API_KEY` or `GEMINI_API_KEY`. |
| `ai_review_agent` | `claude` · `codex` · `gemini` | `claude` | ai-review | The CLI the CI job installs and runs read-only (no shell, edits or web). |

New add-ons are **off when their key is missing**, so `aidlc sync` never switches a new gate on in
an existing project. Add the keys to `aidlc.yaml` (by PR) to adopt them. The one exception is
`plan_gate`, which is `observe` when missing: an existing project gets the plan reminder in the
agent's prompt and a `would-deny` line in `.git/aidlc-audit.log`, and nothing is blocked until the
project raises it to `warn` or `enforce`.

## 2. Project identity

| Key | Type | Default | Example | Read by |
|---|---|---|---|---|
| `project_name` | string | folder name | `fewa-gateway` | standards docs, workflows, PR titles |
| `stacks` | list | detected | `dotnet node` | code-standard, pre-commit, CI, trace-check (picks `.aidlc/stacks/<name>.conf`) |
| `agents` | list | detected, else `claude` | `claude codex cursor` | `aidlc init` / `sync` / `doctor` (which hook configs to generate and check) |
| `ci_provider` | `azure` · `github` · `gitlab` · `none` | detected | `azure` | `init` (pipeline template), `doctor` |
| `default_branch` | string | detected from `origin/HEAD` | `main` | create-pr, CI, standards |
| `tracker` | `azure` · `github` · `gitlab` · `none` | detected from the `origin` remote | `azure` | where work items and PRs live: create-pr, sync-board, refine-backlog, raise-bug, `aidlc connect` |
| `connect` | `cli` · `mcp` · `both` · `none` | `cli` | `both` | how agents reach the tracker. `mcp`/`both`: `init` writes the MCP server into each agent's project config, and the workflows prefer MCP tools. Each person signs in with their own account (`aidlc connect`) |
| `ado_org` | URL | from an Azure DevOps remote | `https://dev.azure.com/your-org` | create-pr, sync-board, sprint-plan, standup, status-report (`az boards` / `az repos`), the Azure DevOps MCP server |
| `ado_project` | string | from an Azure DevOps remote | `fewaTMSv3` | same (`ado_mcp_project` for the MCP server) |
| `gitlab_url` | URL | from a GitLab remote, else `https://gitlab.com` | `https://gitlab.example.com` | the GitLab MCP server (`<gitlab_url>/api/v4/mcp`) |
| `structure` | `single` · `combined` | detected | `combined` | `init`, `doctor` |
| `layout` | `single` · `monorepo` · `workspace` | detected | `workspace` | `init`, `doctor`, `sync` (workspace: every part is its own repo and is checked/synced too) |
| `parts` | list of `folder=role` | detected | `backend=backend frontend=frontend` | `init`, `doctor`, `sync`, AGENTS.md parts table |
| `part_role` | `backend` · `frontend` · `fullstack` | detected | `backend` | AGENTS.md, workflows (which kind of code this repo/part holds) |
| `frameworks` | list | detected | `angular` | CODE-STANDARD sections, AGENTS.md |
| `process_ba` · `process_qa` · `process_dev` · `process_arch` · `process_pm` · `process_ops` | `on` · `off` | `on` (`process_arch` missing: same as `process_dev`) | `process_pm: off` | `init` and `sync`: which workflows and templates are generated and vendored |
| `standard_git` · `standard_code` · `standard_security` | `on` · `off` | `on` | `standard_code: off` | `init` (which documents, hooks and configs are generated), `doctor` |

## 3. Where artifacts live

All paths are relative to the **planning root**. `planning_root` itself is relative to the
directory that holds `aidlc.yaml`.

| Key | Default | DataPlane-style workspace | Read by |
|---|---|---|---|
| `planning_root` | `.` | `..` (service cloned inside the planning repo) | every gate, trace-check, workflows |
| `repo_role` | *(unset)* | `planning` | prompt-gate: set it in the aidlc.yaml of a **separate planning repo** (workspace layout) so the agent there is told it holds no service code. Never set it in a repo that has code. |
| `work_dir` | `docs/work` (`init` default; loader fallback `aaid_artifacts/implementation`) | `aaid_artifacts/implementation` | story-gate, doc-stop-gate, prompt-gate, trace-check |
| `templates_dir` | `docs/templates` | `aaid_artifacts/templates` | story-gate (compares against the template), workflows |
| `planning_dir` | `docs/planning` | `aaid_artifacts/planning` | import-sources (`sources/`), write-brd (`brd.md`), write-prd (`prd.md`), trace-check --plan, requirements-from-code, threat-model, sprint-plan |
| `adr_dir` | `docs/adr` | `docs/adr` (per service) | write-adr, explain-change, code-reviewer |
| `release_dir` | `docs/releases` | `docs/releases` | release-plan, go-live-check |
| `incident_dir` | `docs/incidents` | `docs/incidents` | incident |
| `memory_file` | `docs/memory.md` | `.aaid/memory.md` | remember, explain-change, code-reviewer, every agent via `AGENTS.md` |
| `codemap_file` | `docs/codemap.md` | `docs/codemap.md` (per service) | map-codebase (writes it), document-change (keeps it current), every agent via `AGENTS.md` (read before exploring the code) |
| `planning_marker` | — | — | legacy name for `work_dir`, still read |

## 4. Work items and branches

| Key | Type | Default | Example | Read by |
|---|---|---|---|---|
| `id_regex` | ERE | `[A-Za-z]+-[0-9]+(-[0-9]+)*` | ADO `[0-9]{3,}` · Jira `[A-Z][A-Z0-9]+-[0-9]+` | every gate, trace-check `--branch`, commit-msg |
| `id_shape_types` | `yes` · `no` | `yes` | `no` | issue-type: `yes` treats `E-03` as an Epic and `E-03-06` as a Story (DataPlane). Set `no` for Jira/ADO IDs so the branch prefix decides the type. |

Branch names are `<prefix>/<ID>-<slug>`. The prefix table is in
[SDLC-PHASES.md §6](SDLC-PHASES.md#6-shared-vocabulary).

### Git conventions: branch names and commit messages

The project's branch and commit standard. `aidlc init` writes the defaults below; an architect
(or the project lead, with the architect role) changes them by pull request, and every check
reads the new values: the agent's shell guard, pre-commit, commit-msg and CI. A key missing
from an older `aidlc.yaml` keeps the rule from before these settings existed.

| Key | Type | Default written by init | Missing from aidlc.yaml | Read by |
|---|---|---|---|---|
| `branch_prefixes` | list | `feature bugfix fix hotfix refactor docs test release chore task subtask epic spike` | any prefix (not checked) | bash-guard (a branch the agent creates or renames), pre-commit (the current branch), work-item-check (CI) |
| `branch_require_id` | `yes` · `no` | `yes` | `yes` | the same: a story, task or bug branch names its work item right after the prefix (`feature/1234-merchant-onboarding`). Improvements (`refactor/` `docs/` `test/` `chore/` `perf/` `ci/` `build/` `style/`) never need one. `no` drops the id from branch names; the gates then need the ID override (`.aaid-story`) to find a story |
| `commit_types` | list | `feat fix refactor perf test docs build ci chore revert style` | the same | commit-msg (also run on every commit of a PR by work-item-check) |
| `commit_require_id` | list (may be empty) | `feat fix` | `feat fix refactor perf test revert` | commit-msg: the types that must name their work item; empty = none |
| `commit_max_length` | int | `72` | `72` | commit-msg: the subject's limit |
| `commit_pattern` | ERE | empty | empty | commit-msg: when set, replaces the default subject form with your own. Quote it, and keep ` #` out of it (it starts a comment) |

With a branch standard set, a branch is `<prefix>/<ID>-<slug>`: a prefix from the list, the id,
then a description in lower case with words joined by single hyphens. `release/<version>`
(`release/2.1.0`) is checked only for its form; `main`, `develop`, the default branch and
dependency-bot branches are never checked.

The default commit form is Conventional Commits with an optional scope and an optional work-item
id at the end:

```
<type>(<scope>): <subject> (#<id>)
feat(identity): add new feature for processing payments (#1234)
fix: stop the Safari login redirect loop (#1235)
docs: explain the refund flow
```

The id may also go anywhere in the message, or in a `Refs: <id>` trailer. Example of a team's
own rules:

```yaml
branch_prefixes: feature bugfix hotfix release chore
branch_require_id: no
commit_types: feat fix chore docs
commit_require_id:              # empty: no commit needs an id
commit_pattern: '^(feat|fix|chore|docs)(\([a-z-]+\))?: [A-Z].+$'
```

## 5. What the gates look at

| Key | Type | Default | Example | Read by |
|---|---|---|---|---|
| `source_extensions` | list (no dots) | union of the selected stacks' `extensions` | `cs csproj sql ts html scss` | story-gate, bash-guard, doc-check, prompt-gate |
| `feature_source_pattern` | path with `{area}` | empty (gate off) | `src/app/features/{area}/` | doc-stop-gate, doc-check. Set it **empty on purpose** to turn the feature-document gate off. |
| `feature_doc_path` | path with `{area}` | `docs/features/{area}.md` | | doc-stop-gate, document-change |
| `max_tracked_delete` | int | `20` | `5` | bash-guard: a recursive delete of more tracked files is refused; fewer are asked about |
| `protected_paths` | glob list | empty | `deploy/prod/* config/secrets/*` | story-gate, bash-guard: paths the agent may never modify, **in addition** to the built-in guardrail files |
| `high_risk_paths` | glob list | empty | `src/**/Auth/** **/Migrations/** **/Payments/**` | create-pr, story-complete (security-reviewer mandatory), CODEOWNERS / required reviewers |

## 6. Quality thresholds

| Key | Type | Default | Read by |
|---|---|---|---|
| `p1_min_acs` | int | `3` | write-story, review-artifact, refine-backlog: Definition of Ready for P1 stories |
| `trace_test_globs` | glob list | stack defaults (`tests/* *Tests.cs *.spec.ts *_test.py …`) | trace-check `--tests`: which files count as test code |

## 7. Commands

Workflows run these and never guess. If a command is empty, the workflow uses the selected
stacks' `.conf` values, then asks.

| Key | Example (dotnet) | Example (node) | Example (python) |
|---|---|---|---|
| `build_cmd` | `dotnet build` | `npm run build` | `python -m compileall -q .` |
| `test_cmd` | `dotnet test` | `npm test` | `pytest` |
| `coverage_cmd` | `dotnet test --collect:"XPlat Code Coverage"` | `npm test -- --coverage` | `pytest --cov --cov-report=xml` |
| `e2e_cmd` | | `npx playwright test` | `pytest tests/e2e` |

Formatting and linting are not set here: the quality gate, pre-commit and CI use the per-file `format_check` / `lint_cmd` from each stack's `.conf` through
`code-standard.sh`, so only the changed files are checked.

`coverage_cmd` is what CI's Test step runs when `coverage_mode` is not `off` (defaults come from
each stack's `coverage_cmd`). Its report must be Cobertura XML, LCOV, JaCoCo XML or a Go cover
profile: Angular (Karma) needs the `lcovonly` reporter, Vitest `--coverage.reporter=lcov`.

## 8. Guardrail switches

Each value is `on` or `off`, and the wizard asks about every one. A missing key means `on`.

| Key | Guardrail | Event | Default |
|---|---|---|---|
| `guard_destructive` | destructive-command guard: `rm -rf`, force push, history rewrite, DB drop, mass delete over `max_tracked_delete` | pre-shell | on |
| `guard_intent` | refuse prompts like "delete the whole repo / database" | prompt | on |
| `guard_story` | no acceptance criteria (or bug symptom, or research question) → no generated source | pre-edit, shell writes | on |
| `guard_protected` | the agent may not edit `.aidlc/`, `aidlc.yaml`, agent hook configs, `.githooks/`, CI files, `CODEOWNERS`, `.aaid-story` | pre-edit, pre-shell | on, and **forced on** while any other guard is on |
| `guard_prompt_context` | restate the branch's work-item type, story and plan status and next step, **only when the prompt asks for a code change** (see below) | prompt | on |
| `guard_doc` | the feature document must be newer than the feature code before the agent's turn ends | stop | on |
| `guard_security_edit` | security standard on the agent's edits, once at the end of its turn (fixed point 1); also when `guard_quality` is off | stop | on |
| `guard_quality` | code + security standard on the edited files at end of turn (fixed point 2) | stop | on |
| `hook_pre_commit` | `.githooks/pre-commit`: code + security standard on staged files (fixed point 3) | git | on |
| `hook_commit_msg` | `.githooks/commit-msg`: the commit standard (`commit_*` keys, §4) | git | on |

**Each check runs only for its own case.** What a prompt asks for decides what the prompt hook does:

| The prompt | What is checked |
|---|---|
| a greeting, a question, a document, story or board request | nothing |
| asks for a code change ("implement 123", "add a refund endpoint"), or runs `implement`, `plan-change`, `debug` or `fix-build` | role, work item, acceptance criteria, plan |
| runs another workflow (`/write-story`) | the role that runs it, and its next steps |
| `approve plan` | the plan is validated and stamped |
| contains a deleting verb | the intent guard |

The prompt is recognised from its (English) wording, so a request can be missed. That costs only the
reminder: the gates themselves run when the agent edits a source file, whatever the prompt said.
There they run in order and the first that fails answers: role, work-item id, description,
acceptance criteria, `ready_gate`, `plan_gate`.

Example:

```yaml
gate_mode: warn
guard_doc: off              # this repo documents in docs/architecture/ instead
hook_commit_msg: on
```

### `AIDLC_LOCKED_GUARDS`: org-wide locks

The platform team can lock guardrails **on**, whatever a project's `aidlc.yaml` says. Set the
environment variable to a space-separated list of switch names:

```json
// Claude Code managed settings (generated by aidlc policy)
{ "env": { "AIDLC_LOCKED_GUARDS": "guard_destructive guard_protected guard_security_edit" } }
```

For other agents, set it in the machine or user environment (an MDM-managed profile), and in
the CI pipeline variables. A locked guard that `aidlc.yaml` turns off still runs, and `doctor`
reports the conflict.

### The machine policy file: org-wide locks for every agent

The environment variable depends on how each agent is launched. The **machine policy file**
does not. Every engine reads it on every check, for every agent and every project:

| OS | Path (first found wins) |
|---|---|
| any | `$AIDLC_POLICY_FILE` |
| Linux / macOS | `/etc/imark-aidlc/policy.yaml` |
| Windows | `%ProgramData%\imark-aidlc\policy.yaml` |

```yaml
locked_guards: guard_destructive guard_protected guard_security_edit   # always on
min_gate_mode: enforce        # observe < warn < enforce: a project's gate_mode is raised to this
min_security_mode: enforce
```

Generate it, plus each agent's org-level hook config, with `aidlc policy` or the wizard's
org-wide question (see [ADOPTION.md §4a](ADOPTION.md#4a-org-wide-locking-every-machine-every-agent-every-project)).
It is a guardrail file: no agent may edit it.

## 9. The exemption file `.aaid-story`

It lives at the repository (service) root, is git-ignored, and **only a person writes it**.
The agent is refused, and CI fails any PR that commits it. It has two forms:

**ID override**: names the work item when the branch cannot. This is harmless and needs no
expiry.

```
PAY-41
```

**Exemption**: stands every **process** gate down for a hotfix, build fix or spike. It must
carry an expiry; an undated or expired exemption is ignored, and the agent is told why.

```
Hotfix for prod login outage, INC-4471
expires: 2026-12-06
```

Security and code standards are never exempted.

## 10. Stack files

`.aidlc/stacks/<name>.conf` uses the same flat format. The keys are `name`, `detect`,
`frameworks`, `extensions`, `test_globs`, `build_cmd`, `test_cmd`, `format_check`,
`format_fix`, `lint_cmd`, `tool_probe`, `dep_scan`, `security_rules` and `standard_files`. See
[ARCHITECTURE.md §4](ARCHITECTURE.md#4-languages-and-frameworks--the-stack-registry).

`.aidlc/security-rules.txt` adds project rules to the security standard, one per line:

```
# SEV@@GLOBS@@FLAGS@@REGEX@@MESSAGE      SEV = BLOCK | WARN, FLAGS: i = ignore case, s = secret
BLOCK@@*.cs@@@@LegacyCrypto\.@@Use the platform crypto service
```

## 11. A complete example

```yaml
# aidlc.yaml - written by aidlc init 0.12.0. The agent cannot edit this file; change it by PR.
project_name: fewa-gateway
stacks: dotnet node
agents: claude codex cursor
ci_provider: azure
default_branch: master
ado_org: https://dev.azure.com/your-org
ado_project: fewaTMSv3

gate_mode: observe
security_mode: enforce
trace_mode: warn
ready_gate: on
plan_gate: observe
work_item_mode: warn
design_mode: warn
coverage_mode: warn
coverage_min: 80
ai_review: warn
ai_review_agent: claude

branch_prefixes: feature bugfix fix hotfix refactor docs test release chore task subtask epic spike
branch_require_id: yes
commit_types: feat fix refactor perf test docs build ci chore revert style
commit_require_id: feat fix
commit_max_length: 72

planning_root: .
work_dir: docs/work
templates_dir: docs/templates
planning_dir: docs/planning
adr_dir: docs/adr
release_dir: docs/releases
incident_dir: docs/incidents
memory_file: docs/memory.md
codemap_file: docs/codemap.md
context_mode: compact

id_regex: [0-9]{3,}
id_shape_types: no

source_extensions: cs csproj sql ts html scss css json
feature_source_pattern: src/app/features/{area}/
feature_doc_path: docs/features/{area}.md
max_tracked_delete: 20
protected_paths: deploy/prod/*
high_risk_paths: src/**/Auth/** **/Migrations/** **/Payments/** **/Crypto/**

p1_min_acs: 3

build_cmd: dotnet build
test_cmd: dotnet test
e2e_cmd:

guard_destructive: on
guard_intent: on
guard_story: on
guard_protected: on
guard_prompt_context: on
guard_doc: on
guard_security_edit: on
guard_quality: on
hook_pre_commit: on
hook_commit_msg: on
```
