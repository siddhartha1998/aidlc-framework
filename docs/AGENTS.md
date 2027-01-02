# AI coding agents — support matrix

aidlc does not depend on any one AI agent. The guardrails are one engine (POSIX `sh` in
`.aidlc/hooks/`). Each agent reaches it through `aidlc-hook.sh <agent> <event>`, which:
1. normalises the agent's hook payload,
2. runs the guardrails enabled in `aidlc.yaml`,
3. translates the decision back into what that agent understands.

The design is in [ARCHITECTURE.md §2–3](ARCHITECTURE.md#2-supported-ai-coding-agents).

Two rules hold for every agent:
1. **Git and CI bind everyone.** pre-commit, commit-msg and the CI pipeline do not care which
   agent, or which person, wrote the code. They are the floor.
2. **An approval the agent can grant itself is no approval.** Wherever an agent cannot pause to
   ask a human, `ask` becomes `deny`, with a message telling the person to run the action
   themselves.

---

## 1. Summary

| | Claude Code | Antigravity CLI | OpenAI Codex | Cursor | GitHub Copilot | Gemini CLI (legacy) |
|---|---|---|---|---|---|---|
| Hook config written by `init` | `.claude/settings.json` (or the org plugin) | `.agents/hooks.json` | `.codex/hooks.json` | `.cursor/hooks.json` | `.github/hooks/aidlc.json` | `.gemini/settings.json` |
| Context file | `CLAUDE.md` with the rules (Claude-only project without an existing `AGENTS.md`), else `CLAUDE.md` → `@AGENTS.md` | `AGENTS.md` (and `GEMINI.md`) | `AGENTS.md` | `AGENTS.md` | `AGENTS.md` | `AGENTS.md` (via `context.fileName`) |
| Workflows exposed as | plugin commands / `.claude/commands/` | skills `.agents/skills/<name>/` → `/<name>` | "run the `<name>` workflow" (index in `AGENTS.md`) | `.cursor/commands/*.md` → `/<name>` | `.github/prompts/*.prompt.md` | `.gemini/commands/aidlc/*.toml` → `/aidlc:<name>` |
| **prompt** guard (intent + context) | block + context | block + context, once per prompt (before the turn's first model call) | block + context | block only (no context injection) | **none** (cannot block) | block + context |
| *Next steps* list after a workflow (by role) | from the prompt hook | from the prompt hook | from the prompt hook | from `AGENTS.md` | from `AGENTS.md` | from the prompt hook |
| **pre-edit** (story gate, protected files) | ✔ | ✔ `write_file`/`edit_file` | ✔ every file in the `apply_patch` | ✔ via `preToolUse` `Write` | ✔ `edit`/`create` | ✔ |
| **pre-shell** (destructive guard) | ✔ allow/ask/deny | ✔ allow/ask/deny | ✔ ask → deny | ✔ allow/ask/deny | ✔ ask (CLI) / ask → deny (cloud) | ✔ ask → deny |
| **pre-mcp** (board / repo MCP tools: reads pass, changes ask, deletes deny) | ✔ allow/ask/deny | ✔ allow/ask/deny (`call_mcp_tool` and `mcp_<server>_<tool>`) | ✔ deny; changes go to Codex's own approval | ✔ allow/ask/deny (`beforeMCPExecution`) | not registered (Copilot's own tool approval) | ✔ deny; changes go to Gemini's own confirmation |
| MCP server config written by `init` (`connect: mcp` / `both`) | `.mcp.json` | `.agents/mcp_config.json` | `.codex/config.toml` `[mcp_servers]` | `.cursor/mcp.json` | `.mcp.json` (CLI and VS Code) | `.gemini/settings.json` `mcpServers` |
| **post-edit** (records the edit; the security scan runs at stop. Feedback is used only without a git repository) | ✔ feedback to the model | ✔ the finding is appended to the tool result | ✔ feedback | runs, but no feedback channel (the stop gate re-checks) | ✔ additional context | ✔ replaces the tool result with the finding |
| **stop** (doc gate, quality gate) | ✔ keeps working | ✔ `decision: continue` | ✔ continuation prompt | ✔ `followup_message` | ✔ `decision: block` | ✔ retry with reason |
| When the hook itself fails (crash, timeout, bad output) | blocks only on a deny | **fails open** (the action proceeds) | per Codex | per Cursor | per Copilot | per Gemini |
| Trust step | none | trust the folder if `agy` asks (not documented for the CLI) | trust the project + `/hooks` | none | cloud: file must be on the default branch | approve fingerprinted hooks |
| Org-wide config (`aidlc policy`) | managed settings | user `~/.gemini/config/hooks.json` | system `hooks.json` | enterprise `hooks.json` | user `~/.copilot/hooks/` (CLI only) | system `settings.json` |
| Org-wide lock | machine `policy.yaml` (all agents) | same | same | same | same | same |
| Windows | Git Bash (built in) | `cmd.exe` runs `sh` → on `PATH` | `commandWindows` → `.ps1` shim | PowerShell runs `sh` → on `PATH` | `powershell` field → `.ps1` shim | `sh` on `PATH` |

## 2. Event mapping

| Engine event | Guardrails run | Claude | Antigravity | Codex | Cursor | Copilot | Gemini (legacy) |
|---|---|---|---|---|---|---|---|
| `prompt` | intent-guard, prompt-gate | `UserPromptSubmit` | `PreInvocation` (first model call of each new prompt) | `UserPromptSubmit` | `beforeSubmitPrompt` | not registered | `BeforeAgent` |
| `pre-edit` | story-gate (per file; protected files) | `PreToolUse` `Edit\|Write\|MultiEdit\|NotebookEdit` | `PreToolUse` `^(write_file\|edit_file)$` | `PreToolUse` `^apply_patch$` | `preToolUse` `Write` | `preToolUse` `edit\|create` | `BeforeTool` `write_file\|replace` |
| `pre-shell` | bash-guard | `PreToolUse` `Bash\|PowerShell` | `PreToolUse` `^run_command$` | `PreToolUse` `^Bash$` | `beforeShellExecution` | `preToolUse` `bash\|powershell` | `BeforeTool` `run_shell_command` |
| `pre-mcp` | MCP tool check (built in): get/list/search pass, create/update/merge/run ask, delete deny | `PreToolUse` `mcp__.*` | `PreToolUse` `^(call_mcp_tool\|mcp_.*)$` | `PreToolUse` `^mcp__.*` | `beforeMCPExecution` | not registered | `BeforeTool` `mcp_.*` |
| `post-edit` | edit log | `PostToolUse` (edit tools) | `PostToolUse` `^(write_file\|edit_file)$` | `PostToolUse` `^apply_patch$` | `afterFileEdit` | `postToolUse` `edit\|create` | `AfterTool` `write_file\|replace` |
| `stop` | doc-stop-gate, quality-gate (code standard, security-check) | `Stop` | `Stop` | `Stop` | `stop` | `agentStop` | `AfterAgent` |

## 3. Per agent

### Claude Code
This is the reference implementation. The guardrails were built and tested against its hook
format, and every other agent's payload is normalised to it.
- `.claude/settings.json` calls `sh .aidlc/hooks/aidlc-hook.sh claude <event>`; the reviewer
  subagents (code, security, artifact) are generated into `.claude/agents/`.
- Org-wide: `aidlc policy` writes managed settings with the org hooks and deny rules (reading
  `.env` and keys, force push, `--no-verify`); the machine `policy.yaml` locks guardrails.

### Antigravity CLI (`agy`)
Google replaced Gemini CLI with Antigravity CLI on 2026-06-18. Antigravity **never loads hooks
from `.gemini/settings.json`**, so a project set up for `gemini` is unguarded under `agy`.
Select `antigravity` instead (`init` picks it on a PC with `agy`; `doctor` warns when a project
still has only `gemini`).
- **Hooks**: `.agents/hooks.json`, native format (a hook name, then events; tool events have a
  `matcher` regex on the tool name). Commands run through `sh` on macOS/Linux and `cmd.exe` on
  Windows, so Git's `sh` must be on `PATH` there.
- **Payload**: camelCase (`conversationId`, `cwd`, `lastUserInput`) with the tool call in
  `toolCall: {name, args}`. The args use capitalised keys: `Path`, `Content`, `Target`,
  `Replacement`, `CommandLine`. MCP calls come as `call_mcp_tool` (`ServerName`, `ToolName`) or
  `mcp_<server>_<tool>`. The dispatcher normalises all of it.
- **Prompt**: a workspace hooks file has no per-prompt event. The prompt hook runs on
  `PreInvocation`, before every model call, and the engine acts only on the first call of a new
  prompt (the others answer `{}` at once). Guidance goes in as an injected system message. A
  refused prompt shows the person an error and ends the turn before the model is called.
- **Decisions**: PreToolUse `{"decision":"deny"|"ask","reason":…}` (Antigravity has a real
  `ask`). A post-edit finding is appended to the tool result (`overwriteResult`). Stop:
  `{"decision":"continue","reason":…}`.
- **Fails open.** A crashed or timed-out hook, or invalid output, lets the action proceed. The
  adapter always prints valid JSON, and pre-commit and CI still check everything. Antigravity's
  organization-required hooks fail closed; consider them where your plan has them.
- **Workflows** become skills, `.agents/skills/<name>/SKILL.md`, run as `/<name>`. Codex and
  Copilot also read `.agents/skills/`, so in a mixed team they see the workflows as skills too.
- **MCP**: `.agents/mcp_config.json` (`serverUrl` for remote servers).
- **Not verified in a live `agy` session yet**, nor documented for the CLI: the hook's working
  directory (the generated command is relative to the project root, like Cursor's) and whether
  the CLI asks you to trust a project's hooks. Run `aidlc selftest` and one real prompt in `agy`
  before relying on it.

### Gemini CLI (legacy)
Kept for teams still on Gemini CLI. Under Antigravity CLI none of this is loaded; see above.
- Payloads already use `tool_input.file_path` and `tool_input.command`, so only the event names
  and the output differ. A deny becomes `{"decision":"deny","reason":…}`. Gemini has no `ask`,
  so asks become denies.
- On `AfterTool`, a `deny` replaces the tool result with the security finding, which is how
  the model learns about it.
- `AfterAgent` with `decision: deny` sends the reason back as a correction prompt. Its
  `stop_hook_active` prevents loops.
- Project hooks are fingerprinted: a changed command shows as an untrusted hook until approved.
- Timeouts are in **milliseconds**.

### OpenAI Codex
- File edits arrive as `apply_patch`, with the patch text in `tool_input.command`. The
  dispatcher extracts every `*** Add File:`, `*** Update File:`, `*** Delete File:` and
  `*** Move to:` path and runs the story gate per file. The first deny wins.
- `PreToolUse` supports `allow` and `deny` only. An `ask` is unsupported (the hook run fails
  and the tool proceeds), so the dispatcher **never emits ask for Codex**; it denies instead.
- No project-directory variable is exported. The generated commands resolve the repository
  with `git rev-parse --show-toplevel`.
- Project hooks load only in **trusted** projects, and must be trusted again after any change
  (`/hooks`). Timeouts are in **seconds**.

### Cursor
- Cursor has no dedicated pre-edit event. `preToolUse` with matcher `Write` fires before agent
  writes, and the dispatcher finds the path under any of `file_path`, `filePath`, `path`,
  `target_file`. If it cannot find a path, the pre-edit check fails open, and the post-edit and
  stop gates still run.
- `beforeSubmitPrompt` can block (`continue: false`) but **cannot add context**, so the
  prompt-gate reminder is not delivered in Cursor. The rules still reach the model through
  `AGENTS.md`.
- `afterFileEdit` has no output channel. Security findings after an edit are recorded, and the
  stop gate (`followup_message`) makes the agent fix them before the turn ends.
- Cursor also loads Claude Code hooks from `.claude/settings.json` when *third-party configs*
  is on (the default). With Claude selected too, one action can trigger both, and the
  dispatcher dedupes on the normalised payload.
- On Windows, Cursor runs hook commands through PowerShell, so `sh` (Git for Windows) must be on
  `PATH`.

### GitHub Copilot (CLI and cloud agent)
- Config is `.github/hooks/aidlc.json` (`"version": 1`). The **cloud agent reads it only from
  the default branch**, and only the `bash` field (or `command`) runs there.
- `toolArgs` can arrive as a JSON **string**; the dispatcher unescapes it before reading
  `command` and the path.
- `preToolUse` supports `allow`, `deny` and `ask`. The cloud agent and CLI autopilot mode turn
  `ask` into `deny`. Exit code 2 and crashes deny; timeouts fail open.
- `userPromptSubmitted` output from command hooks is dropped, so **the intent guard and the
  prompt reminder cannot run in Copilot**. The destructive-command guard, story gate, security
  checks, stop gate, pre-commit and CI still do.
- The Copilot CLI also reads `.claude/settings.json` hooks, and dedupe handles the overlap.

## 4. Tier-2 agents (no native hooks we adapt)

Windsurf, Cline, Roo, Aider, JetBrains Junie, Amazon Q Developer and anything else that reads
`AGENTS.md` get:
- the project context, the non-negotiable rules and the workflow index from `AGENTS.md`
- the role workflows in `.aidlc/workflows/<name>.md`; ask the agent to "run the write-story
  workflow"
- **enforcement at pre-commit and CI only**

That is a real gap. Nothing stops such an agent writing code without a story; it is only caught
at commit (code and security standards) and at the PR (trace check, review). Teams that need
the process gates in-agent should use a tier-1 agent. If an agent you rely on gains hooks, add
it (§5).

## 4a. Skills and token economy

**Skills.** `init` writes the framework's skills (`skills/<name>/SKILL.md`, in the
[Agent Skills](https://agentskills.io) format) where each selected agent finds them:

| Agent | Reads skills from (project) |
|---|---|
| Claude Code | `.claude/skills/<name>/SKILL.md` |
| Antigravity CLI, Codex, Gemini CLI, GitHub Copilot | `.agents/skills/<name>/SKILL.md` (Copilot also reads `.claude/skills/`) |
| Cursor | not confirmed in Cursor's docs; it reads the same rules from `AGENTS.md` |

An agent loads only each skill's name and description up front, and the body when the task
calls for it. A skill costs almost nothing until it is used, unlike a line in `AGENTS.md`, which
is read in every session. The first skill is **`coding-discipline`**: think before coding,
simplest code that meets the criteria, surgical changes, checkable goals. It follows the four
principles collected in
[andrej-karpathy-skills](https://github.com/multica-ai/andrej-karpathy-skills), rewritten around
this framework's stories, acceptance criteria and AC-tagged tests. `AGENTS.md` carries a
five-line summary of it, so the rules hold even when the skill is not loaded.

- Skills are the team's to edit. `aidlc sync` adds a new framework skill but never overwrites an
  existing one.
- Like the rest of the agent configuration, they are protected from the agent (`.claude/`,
  `.agents/`). People change them by pull request.
- Copilot with Claude Code in the same project may list a skill twice (it reads both folders).
  Both copies are the same.

**Token economy.** Tokens go on three things: the guidance added to prompts, the agent
rediscovering the codebase in every session, and long answers. The framework cuts each one:

| Where tokens go | What the framework does |
|---|---|
| The hook guidance on a prompt (~450 tokens) | only when the prompt asks for a code change or runs a workflow; then `context_mode: compact`: in full once per session, then only its headlines while it is unchanged; paths relative to the project ([CONFIGURATION.md](CONFIGURATION.md)) |
| Exploring the code each session | `/map-codebase` writes `docs/codemap.md` (where things are). `AGENTS.md` tells the agent to read it and the project memory's *Gotchas* before exploring. `document-change` keeps the map current. |
| Relearning the same lesson | `/remember` writes it to `docs/memory.md` once |
| Rules nobody needs right now | skills and workflows load only when used; `AGENTS.md` keeps the short version |
| Reading and repeating | `AGENTS.md`: search, then read the part needed; do not re-read; answer with the change, not the file |

## 5. Adding a new agent

Allow about half a day, and no changes to any guardrail:
1. **Adapter**: add a case to `.aidlc/hooks/aidlc-hook.sh` (source:
   `engine/aidlc-hook.sh`), and a translation file `agents/<agent>/adapter.sh` defining `aidlc_answer`:
   - **input**: map the agent's event names to `prompt | pre-edit | pre-shell | post-edit | stop`,
     and its payload keys to `session_id`, `cwd`, `prompt`, `tool_input.file_path`,
     `tool_input.command` and `stop_hook_active`
   - **output**: translate `deny` / `ask` / `context` / `block` / `systemMessage` into the
     agent's response format. If it has no `ask`, emit `deny`.
2. **Generator**: add a function in `bin/aidlc` that writes the agent's hook config (merging
   into an existing file, or writing `.aidlc-proposed`), plus its workflow wrappers if it has
   project-level commands. Add the agent to the wizard's agent question and to `doctor`.
3. **Tests**: add cases to `tests/run-adapters.sh` covering one real payload per event, taken
   from the agent's documentation:
   - a deny for a protected file
   - a deny for `rm -rf`
   - an allow for an ordinary edit
   - a stop block
4. **Docs**: add a row to the tables above, and its setup notes to [ADOPTION.md §4](ADOPTION.md#4-per-agent-setup-notes).

## 6. Sources

Hook contracts were taken from each vendor's documentation (checked 2026-12):
- Claude Code hooks: https://docs.claude.com/en/docs/claude-code/hooks
- Antigravity CLI hooks: https://antigravity.google/docs/hooks/ (migration from Gemini CLI: https://antigravity.google/docs/cli/gcli-migration/)
- Gemini CLI hooks reference: https://geminicli.com/docs/hooks/reference/  (legacy)
- OpenAI Codex hooks: https://developers.openai.com/codex/hooks
- Cursor hooks: https://docs.grok.com/build/agents-window/hooks (redirected from cursor.com/docs/agent/hooks)
- GitHub Copilot hooks reference: https://docs.github.com/en/copilot/reference/hooks-reference

MCP servers and their sign-in (checked 2026-12):
- Azure DevOps MCP server (local, `npx @azure-devops/mcp`): https://github.com/microsoft/azure-devops-mcp
- Azure DevOps remote MCP server (Entra-only orgs; Claude Code and Cursor need an app
  registration, Codex unsupported, so not the default): https://learn.microsoft.com/azure/devops/mcp-server/remote-mcp-server
- GitHub MCP server (hosted): https://docs.github.com/en/copilot/how-tos/provide-context/use-mcp-in-your-ide/set-up-the-github-mcp-server
- GitLab MCP server (built in, `/api/v4/mcp`): https://docs.gitlab.com/user/model_context_protocol/mcp_server/

Vendors change these formats. When an agent updates, re-check its page and run
`sh tests/run-all.sh`. The dispatcher tests pin the payload shapes we rely on.
