# aidlc architecture — any language, any AI coding agent

This page is the design contract for v0.3. Every script, generator and doc follows it.
[SDLC-PHASES.md](SDLC-PHASES.md) is the *process* contract; this is the *mechanism*.

## 1. Three principles

1. **One engine, thin adapters.** The guardrails are POSIX `sh` scripts that speak one internal
   format. Each AI agent gets a ~30-line adapter case that translates its hook payload in and
   the decision out. Supporting a new agent never means rewriting a guardrail.
2. **Everything in the repo, versioned.** `aidlc init` vendors the engine into `.aidlc/` at a
   pinned framework version. Every agent, the git hooks and CI run *the same files*. `aidlc sync`
   upgrades them; CI fails if they drift from the pinned version.
3. **Ask, then generate.** `aidlc init` asks about every guardrail, stack and agent, records the
   answers in `aidlc.yaml`, and generates only what was chosen. It never overwrites an existing
   file; where it cannot merge it writes `<file>.aidlc-proposed`. Re-running is harmless.

## 2. Supported AI coding agents

| Agent | Enforcement | Hook config generated | Context file | Workflows exposed as |
|---|---|---|---|---|
| **Claude Code** | native hooks, all 5 events | `.claude/settings.json` (or the `aidlc-guardrails` plugin) | `CLAUDE.md` → imports `AGENTS.md` | plugin commands, or `.claude/commands/*.md` |
| **Antigravity CLI** | native hooks (prompt via PreInvocation, once per prompt) | `.agents/hooks.json` | `AGENTS.md` | skills `.agents/skills/<name>/` |
| **Gemini CLI** (legacy) | native hooks, all 5 events | `.gemini/settings.json` | `AGENTS.md` via `context.fileName` | `.gemini/commands/aidlc/*.toml` |
| **OpenAI Codex** | native hooks, all 5 events (edits arrive as `apply_patch`) | `.codex/hooks.json` (project must be trusted) | `AGENTS.md` | `AGENTS.md` workflow index |
| **Cursor** | native hooks; prompt hook can block but not add context | `.cursor/hooks.json` | `AGENTS.md` | `.cursor/commands/*.md` |
| **GitHub Copilot** (CLI, cloud agent) | pre-tool, post-tool, stop; prompt hook cannot block | `.github/hooks/aidlc.json` (must be on the default branch for the cloud agent) | `AGENTS.md` | `.github/prompts/*.prompt.md` |
| **Any other agent** (Windsurf, Cline, Aider, Junie, Amazon Q, …) | none in-agent → **pre-commit + CI only** | — | `AGENTS.md` | `AGENTS.md` workflow index |

Layer D (pre-commit, commit-msg, CI, branch policy) is agent-independent and is the only layer
that binds every agent and every person. The in-agent hooks make the rules arrive *early*; CI
makes them *binding*.

**Duplicate-run protection.** Cursor and the Copilot CLI also load Claude Code hooks from
`.claude/settings.json`. When a project selects several agents, the same guardrail may be
invoked twice for one action. The dispatcher dedupes on the *normalised* payload (one lock per
event + payload hash, 10 s window, `mkdir` as the atomic lock under `.git/aidlc-dedupe/`). A
deny from either invocation still wins, because every agent treats any deny as final.

## 3. The engine (`.aidlc/hooks/`)

```
aidlc-hook.sh <agent> <event>     THE entry point every agent calls
aidlc-hook.ps1                    Windows shim: finds Git's sh.exe, pipes stdin through
aidlc-config.sh                   reads aidlc.yaml → AIDLC_* variables (incl. guard_* switches)
issue-type.sh                     work-item type from id / branch
intent-guard.sh  prompt-gate.sh   event: prompt
story-gate.sh                     event: pre-edit   (per file)
plan-gate.sh                      plan gate: sourced by story-gate, prompt-gate, work-item-check; --approve on the prompt "approve plan"
bash-guard.sh                     event: pre-shell
security-check.sh                 event: stop, through quality-gate.sh (post-edit only without a git repository)
doc-stop-gate.sh quality-gate.sh  event: stop
code-standard.sh                  format/lint per stack: used by quality-gate, pre-commit, CI
security-check.sh                 also: --staged (pre-commit), --diff <ref> (CI), --files ...
trace-check.sh                    AC → TC → test code (QA, CI)
design-check.sh                   CI: a change to high_risk_paths adds or cites an ADR / threat model
coverage-check.sh                 CI: line coverage from Cobertura / LCOV / JaCoCo / Go reports >= coverage_min
ai-review.sh                      CI: the code-reviewer agent, headless and read-only, on the PR diff
doc-check.sh                      on-demand: which changed features still owe a document
aidlc-org-hook.sh                 org-wide (machine-level) hook launcher; steps aside where a project has its own hooks
```

### Internal (canonical) hook format

The guardrail scripts read Claude-Code-shaped JSON, because that is what they were built and
tested against. The dispatcher builds it for every agent:

```json
{"session_id":"…","cwd":"…","hook_event_name":"…","prompt":"…","stop_hook_active":false,
 "tool_input":{"file_path":"/abs/path","command":"…"}}
```

and the scripts answer in one of four shapes:

| Script output | Meaning |
|---|---|
| `hookSpecificOutput.permissionDecision: deny / ask` + `permissionDecisionReason` | refuse / ask the human |
| `hookSpecificOutput.additionalContext` | add context for the model |
| `decision: block` + `reason` | stop-event: keep working; post-edit: feedback |
| `systemMessage` | warning shown to the user |

### Events and per-agent mapping

| Event | Claude | Antigravity | Gemini (legacy) | Codex | Cursor | Copilot |
|---|---|---|---|---|---|---|
| `prompt` | UserPromptSubmit | PreInvocation (first model call of a new prompt) | BeforeAgent | UserPromptSubmit | beforeSubmitPrompt | — (cannot block) |
| `pre-edit` | PreToolUse `Edit\|Write\|MultiEdit\|NotebookEdit` | PreToolUse `^(write_file\|edit_file)$` | BeforeTool `write_file\|replace` | PreToolUse `^apply_patch$` | preToolUse `Write` | preToolUse `edit\|create` |
| `pre-shell` | PreToolUse `Bash\|PowerShell` | PreToolUse `^run_command$` | BeforeTool `run_shell_command` | PreToolUse `^Bash$` | beforeShellExecution | preToolUse `bash\|powershell` |
| `post-edit` | PostToolUse (edit tools) | PostToolUse `^(write_file\|edit_file)$` | AfterTool `write_file\|replace` | PostToolUse `^apply_patch$` | afterFileEdit | postToolUse `edit\|create` |
| `stop` | Stop | Stop | AfterAgent | Stop | stop | agentStop |

Payload normalisation (the dispatcher):
- **file path** — first of `file_path`, `filePath`, `path`, `absolute_path`, `target_file`, `Path`
  (Antigravity: inside `toolCall.args`);
  Codex `apply_patch` → every `*** Add|Update|Delete File: <path>` and `*** Move to: <path>`
  line in the patch; each file is checked separately and the first deny wins.
- **command** — `command` (Antigravity: `CommandLine`); Copilot `toolArgs` arrives as a JSON *string*
  and is unescaped first.
- **session** — `session_id`, `sessionId`, `conversation_id` or `conversationId`; the prompt is
  `prompt`, or Antigravity's `lastUserInput`.
- **stop re-entry** — `stop_hook_active: true`, Antigravity `continuationActive: true`, or Cursor
  `loop_count > 0`.

Decision translation:

| Canonical | Claude / Codex | Antigravity | Gemini (legacy) | Cursor | Copilot |
|---|---|---|---|---|---|
| deny | as is | `{"decision":"deny","reason"}` | `{"decision":"deny","reason"}` | `{"permission":"deny","user_message","agent_message"}` | `{"permissionDecision":"deny","permissionDecisionReason"}` |
| ask | as is (Codex: **deny**, it has no ask) | `{"decision":"ask","reason"}` | **deny** with "a person must run/approve this" | `permission: ask` | `permissionDecision: ask` (cloud agent treats it as deny) |
| prompt block | `decision: block` | `injectSteps` `errorMessage` + `terminationBehavior: terminate` | `decision: deny` | `{"continue":false,"user_message"}` | n/a |
| prompt context | `additionalContext` | `injectSteps` `systemMessage` | `hookSpecificOutput.additionalContext` | dropped (unsupported) | n/a |
| stop block | `decision: block` | `{"decision":"continue","reason"}` | `{"decision":"deny","reason"}` | `{"followup_message"}` | `decision: block` |
| post-edit feedback | `decision: block` / context | `overwriteResult` (finding appended to the tool result) | `{"decision":"deny","reason"}` (replaces tool result) | none (stop gate re-checks) | `additionalContext` |

`ask` becomes `deny` wherever the agent cannot ask: an approval the agent can grant itself is no
approval. The deny text tells the person to run the command themselves.

### Speed: a hook that is slow gets switched off

Hooks run on every tool call and every commit, and starting a process costs 30–400 ms on
Windows. The rules, enforced by `tests/run-bash-guard.sh … dispatcher` (the fast paths must
never change a decision):

| Situation | What happens |
|---|---|
| Any hook | the payload is parsed in **one** `awk` pass; `aidlc.yaml` (all layers) in one more; guardrail scripts started by the dispatcher reuse that parse (`aidlc_export`) |
| `pre-shell`, a command no guard acts on (`dotnet build`, `npm test`, `ls`, `git status`, `find` without `-delete`, `sed` without `-i`) | answered inside the parse: no config read, no guardrail process |
| `pre-mcp` of a read tool (`get_*`, `list_*`, `search_*`) | answered inside the parse: the tool name decides; create/update/merge/run ask, delete is refused |
| `pre-edit` of a non-source, non-protected file (docs, images, notes) | allowed without starting the story gate |
| `post-edit` | the edit log is appended in-process, nothing else: the files are scanned together at `stop` (and again at commit and in CI) |
| `prompt` | a question, greeting or document request is answered inside the parse; the intent guard runs only when the prompt contains a deleting verb; the prompt reminder is cached until the branch, a story, the edit log or 10 minutes change |
| `stop` | skipped entirely when the session edited nothing, or nothing since the last clean stop |
| pre-commit | nothing staged → exits at once; only docs/images/lock files staged → skips formatters and linters (the security scan still runs) |

### Guardrail switches

Every guardrail can be turned on or off per project in `aidlc.yaml` (the wizard asks about each):

| Key | Guardrail | Event(s) | Default |
|---|---|---|---|
| `guard_destructive` | destructive-command guard (rm -rf, force push, DB drop, mass delete) | pre-shell | on |
| `guard_intent` | refuse "delete the repo/database" style prompts | prompt | on |
| `guard_story` | no acceptance criteria → no generated code | pre-edit, pre-shell writes | on |
| `guard_protected` | the agent may not edit its own guardrails (`.aidlc/`, hooks, CI, `aidlc.yaml`) | pre-edit | on — cannot be switched off when any other guard is on |
| `guard_prompt_context` | restate this branch's rules (story, criteria, plan) when the prompt asks for a code change | prompt | on |
| `guard_doc` | feature document owed before the turn ends | stop | on |
| `guard_security_edit` | security standard on the agent's edits, once at the end of its turn (fixed point 1); also when `guard_quality` is off | stop | on |
| `guard_quality` | code + security standard at end of turn (fixed point 2) | stop | on |
| `hook_pre_commit` | pre-commit: code + security standard (fixed point 3) | git | on |
| `hook_commit_msg` | commit-msg: Conventional Commits + work-item id | git | on |
| `ci_provider` | CI checks (fixed point 4): `azure` \| `github` \| `gitlab` \| `none` | CI | detected |
| `ready_gate` | code only for a story whose Readiness is `ready` (a READY review verdict) | pre-edit, pre-shell writes | off when missing |
| `work_item_mode` · `design_mode` · `coverage_mode` · `ai_review` | the CI add-ons: work-item check, design check, coverage floor, AI review (`off` \| `warn` \| `enforce`) | CI | off when missing |

The add-ons are **off when their key is missing**, unlike the guardrails above: a guardrail key
missing from an older `aidlc.yaml` must never switch protection off, and a new gate must never
switch itself on in a project that has not chosen it.

The platform team can lock guardrails on org-wide: the `env` block of managed settings (or the
CI/agent environment) sets `AIDLC_LOCKED_GUARDS="guard_destructive guard_protected guard_security_edit"`,
and the dispatcher treats those as on whatever `aidlc.yaml` says.

## 4. Languages and frameworks — the stack registry

`stacks/<name>/stack.conf` (flat `key: value`, readable by `sh`) describes one language ecosystem.
`aidlc init` detects every stack present (a monorepo can have several) and vendors the chosen
confs into `.aidlc/stacks/`. `code-standard.sh`, the pre-commit hook, the quality gate, CI and
the trace check all read them — nothing is hard-coded per language any more.

```
name:            python
detect:          pyproject.toml requirements.txt setup.py setup.cfg Pipfile      # any file present => stack
frameworks:      django=manage.py fastapi=@fastapi flask=@flask                    # =file, or =@token found in the detect files
extensions:      py pyi
test_globs:      tests/* test_*.py *_test.py */tests/*
build_cmd:       python -m compileall -q .
test_cmd:        pytest
format_check:    ruff format --check {files}
format_fix:      ruff format {files}
lint_cmd:        ruff check {files}
tool_probe:      ruff                                                               # skip format/lint if absent
dep_scan:        pip-audit
security_rules:  BLOCK@@*.py@@@@\beval\(@@eval() on untrusted input is code execution
standard_files:  ruff.toml .editorconfig                                            # stacks/python/… copied if absent
```

Shipped stacks: `dotnet`, `java` (Maven/Gradle), `kotlin`, `node` (JS/TS; Angular, React, Next,
Vue, NestJS, Express), `python` (Django, FastAPI, Flask), `go`, `rust`, `php` (Laravel, Symfony),
`ruby` (Rails), `swift`, `dart` (Flutter), `cpp` (CMake), `scala`, `elixir`, `sql`, and `generic`.
Adding a language = adding one `.conf` (and optional standard files). No script changes.

## 5. What `aidlc init` generates

**Only what the project chose.** The framework is split into components (`engine/`, `context/`,
`agents/<name>/`, `stacks/<name>/`, `processes/<name>/`, `standards/`, `ci/<provider>/`). A
lightweight install is a sparse git clone of the core; `init` runs `git sparse-checkout add` for
each component the answers need, and generates from those alone:

- **context file** — any non-Claude agent selected → `AGENTS.md` (+ a `CLAUDE.md` importing it
  if Claude is selected too); Claude only → `CLAUDE.md` holds the rules and no `AGENTS.md` exists
- **engine** — `.aidlc/hooks/` gets the dispatcher, the protected-files gate, and only the
  scripts of the guardrails, standards and processes switched on in `aidlc.yaml`
  (`engine_files` in `bin/aidlc`); `aidlc sync` re-applies the list after `aidlc.yaml` changes
- **adapters** — `.aidlc/hooks/adapters/<agent>.sh` for the selected agents only; the `.ps1`
  shim only with Codex or Copilot
- **stacks** — the selected stacks' confs, code-standard sections and tool configs only

The wizard runs seven steps in SDLC order: project (structure, parts, stacks), AI agents, BA,
QA, Dev (+ PM, Release/Ops), guardrails, standards. A process or standard answered "no"
generates nothing. The tree below is a **single** repo with everything on. For a **combined
monorepo** it is generated once at the root, and each part gets a layered `aidlc.yaml`, a nested
`AGENTS.md` and its stack's tool configs. For a **combined workspace** (DataPlane model) the root
planning repo gets the planning half (no CI, no code standard), and each part repo gets the
code half with `planning_root: ..`.

```
aidlc.yaml                          every answer, flat keys (the agent cannot edit it)
AGENTS.md                           universal agent context + workflow index (all agents)
CLAUDE.md                           "@AGENTS.md" + Claude specifics          (if Claude selected)
.aidlc/VERSION                      framework version + sha of each vendored file
.aidlc/hooks/*                      the engine (section 3)
.aidlc/stacks/*.conf                the selected stacks
.aidlc/workflows/*.md               every role workflow (agent-neutral)
.aidlc/security-rules.txt           project additions to the security standard
.claude/settings.json | .gemini/settings.json | .codex/hooks.json | .cursor/hooks.json | .github/hooks/aidlc.json
.cursor/commands/ .gemini/commands/aidlc/ .github/prompts/      thin wrappers → .aidlc/workflows/<name>.md
.githooks/pre-commit  .githooks/commit-msg
docs/standards/GIT-STANDARD.md      branch naming, commit format, PR rules, protected branches
docs/standards/CODE-STANDARD.md     per selected stack: formatter, linter, naming, tests, review checklist
docs/standards/SECURITY-STANDARD.md the rules security-check.sh enforces, plus OWASP/secret/dependency policy
docs/templates/*.md                 story, bug, research, test-plan, prd, adr, review, feature-doc, …
docs/work/ docs/planning/ docs/adr/ docs/memory.md
.editorconfig + per-stack linter/formatter configs              only if absent
PR template (.github/ or .azuredevops/)  + CI pipeline (or a *.aidlc-proposed merge file)
```

## 6. Workflows (role commands) are agent-neutral

Each workflow is one markdown file in `plugins/<role-plugin>/commands/`. It is written for *any*
agent: it names actions ("read the file", "run the test command from aidlc.yaml"), never one
agent's tool names. Paths and commands come from `aidlc.yaml`, never literals. `aidlc init`
copies them to `.aidlc/workflows/` and generates per-agent wrappers that say only "follow
`.aidlc/workflows/<name>.md`". The reviewer agents are vendored to `.aidlc/agents/` (and `.claude/agents/`).

| Plugin | Workflows |
|---|---|
| `aidlc-core` | `aidlc` (what do I run next), `remember`, `map-codebase`, `review-artifact` |
| `aidlc-ba` | `import-sources`, `write-brd`, `write-prd`, `write-story`, `refine-backlog`, `requirements-from-code` |
| `aidlc-dev` | `start-work`, `implement`, `review-code`, `debug`, `explain-change`, `document-change`, `story-complete`, `create-pr`, `fix-build` |
| `aidlc-arch` | `write-design`, `review-design`, `tech-stack-decision`, `write-adr`, `threat-model` (+ the `architecture-reviewer` agent) |
| `aidlc-qa` | `test-plan`, `automate-tests`, `trace-check`, `raise-bug`, `qa-signoff` |
| `aidlc-pm` | `sprint-plan`, `standup`, `sprint-review`, `status-report` |
| `aidlc-ops` | `release-plan`, `go-live-check`, `incident` |
