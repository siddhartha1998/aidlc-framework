# Architect guide — design, decisions, threat models

**Audience: architects** (and tech leads who carry the architect role). You own the *shape* of
the system: the designs stories are built against, the decisions that are expensive to reverse,
the technology choices, and the threat models for high-risk work. The framework gives each of
those a workflow, a template and a reviewer, and the CI design check makes sure high-risk code
does not merge without one.

Workflow names below are agent-neutral. Run them as follows:
- `/write-design` in Claude Code and Cursor
- `/write-design` in Antigravity CLI (`/aidlc:write-design` in legacy Gemini CLI)
- the `write-design` prompt in Copilot
- in Codex or any other agent, say "run the write-design workflow"

Set up by `aidlc init` (step 5, "Set up the Architect process?") as `process_arch: on`.

---

## 1. Where the architect works in the lifecycle (phase 2)

```
PRD approved ─► write-design ─► review-design ─► (READY) ─► developer: start-work
                    │
                    ├─► write-adr            a decision that is hard to reverse
                    ├─► tech-stack-decision  a framework, library, database or service
                    └─► threat-model         high_risk_paths, payments, auth, personal data
```

| Workflow | Use it when | It writes |
|---|---|---|
| `write-design <ID>` | a story or epic adds a component, integration, data-model change, public contract, cross-part change, or touches `high_risk_paths` | `<work_dir>/<ID>/design.md` from `design-template.md` |
| `review-design <path or PR>` | a design or ADR needs a verdict; a PR may drift from the design | `design-review.md` with READY / READY_WITH_FIXES / NOT_READY |
| `tech-stack-decision` | choosing technology | a `Proposed` ADR with a weighted options table and a PoC plan |
| `write-adr` | any hard-to-reverse decision | `<adr_dir>/<NNNN>-<slug>.md` |
| `threat-model <ID>` | high-risk scope | `<work_dir>/<ID>/threat-model.md` (or `<planning_dir>/threat-model.md`) |

The `architecture-reviewer` agent gives `review-design` an independent, read-only review: fit to
requirements, consistency with accepted ADRs, data and migration safety, interfaces, failure
modes, security, operability.

**The agent drafts; you decide.** Every workflow lays out options and marks choices `PROPOSED`
until a person accepts them.

## 2. What is enforced, not just suggested

| Rule | Enforced by | Setting |
|---|---|---|
| A PR touching `high_risk_paths` adds or cites an ADR or threat model | the CI design check (`design-check.sh`) | `design_mode: warn` / `enforce` |
| Code starts only on a story reviewed READY | the ready gate in the agent's hooks | `ready_gate: on` |
| The agent cannot edit ADR-protected rules in `AGENTS.md`, hooks or CI | the protected-file guard | always on |

The design check passes when the PR:
1. adds or changes a file in `adr_dir` or a `*threat-model*.md`; or
2. has a commit message naming an ADR that exists (`ADR-0007`, `ADR-7`); or
3. is on a branch whose story names an existing ADR, or whose story folder holds `threat-model.md`.

So the habit that satisfies it is simple: **name the ADR in the story** (`write-design` does it
for you, in the design's section 9 and the story).

## 3. Settings you own

| Key | Decide |
|---|---|
| `high_risk_paths` | auth, tenancy, payments, crypto, migrations, PAN/PII handling. The design check, the security reviewer and CODEOWNERS all use it. Globs, case-insensitive: `**/Auth/** **/Migrations/**`. |
| `adr_dir` | where ADRs live (default `docs/adr`); numbering `<NNNN>-<slug>.md` |
| `design_mode` | `warn` while the team learns the habit, then `enforce` |

## 4. Brownfield

On an existing system, start with `requirements-from-code` (BA) and record the decisions already
in the code as ADRs with `Recorded: retrospectively` (`write-adr` step 4). Set `design_mode: warn`
first: the warnings show which high-risk areas change most often without a recorded design.
