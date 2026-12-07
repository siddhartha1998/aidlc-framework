# Changelog

All notable changes to imark-aidlc. Versions follow [semver](https://semver.org): a project
bumps its pinned version deliberately with `aidlc sync`.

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
- Default repository: `https://dev.azure.com/imarkdevops/aidlc-framework/_git/aidlc-framework`.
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
