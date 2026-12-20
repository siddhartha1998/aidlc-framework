# Tech lead guide — onboarding, design, high-risk review, rollout

Design workflows (write-design, review-design, tech-stack-decision, write-adr, threat-model) are
covered in the [architect guide](architect.md); this guide covers the rest.

**Audience: tech leads and architects.** You own the *how*: the architecture, the decisions and
why they were made, the threat model, review of high-risk changes, and the health of the AI
setup itself. That means the context the agents read, the memory they learn from, and how
strict the gates are.

Workflow names below are agent-neutral. Run them as follows:
- `/write-adr` in Claude Code and Cursor
- `/write-adr` in Antigravity CLI (`/aidlc:write-adr` in legacy Gemini CLI)
- the `write-adr` prompt in Copilot
- in Codex or any other agent, say "run the write-adr workflow"

---

## 1. Onboarding a repository (phase 0)

```sh
sh <path>/imark-aidlc/bin/aidlc init <repo>      # the wizard: stacks, agents, every guardrail
sh <path>/imark-aidlc/bin/aidlc doctor <repo>    # until "0 failing"
```

Decide these yourself rather than accepting defaults blindly:

| Decision | Questions to ask |
|---|---|
| `agents` | Which agents do people *actually* use here? Every unlisted one is tier 2: git and CI enforcement only. |
| `source_extensions` | Does it include generated code, config that is really code (`*.json` schemas, `*.sql`) and IaC? |
| `feature_source_pattern` | Does the code have feature folders? If not, leave it empty: a doc gate that maps code to the wrong document trains people to click past it. |
| `high_risk_paths` | auth, tenancy, payments, crypto, migrations, PAN/PII handling. These get the security reviewer and Platform/security code owners. |
| `protected_paths` | anything the agent must never touch: `deploy/prod/*`, signed configs, key-ceremony scripts |
| `gate_mode` | `enforce` for new repos. Existing repos go observe → warn → enforce (§6). |
| `trace_mode` | `warn` until QA has tagged the P1 tests, then `enforce` |

Then:
1. Fill in `AGENTS.md`: what the service is, who calls it, and what it must never do.
2. Set up branch policy ([ADOPTION.md §6](../ADOPTION.md#6-branch-policy-fixed-point-4-is-only-binding-if-ci-is-required)),
   including Platform as required reviewers on the guardrail files.
3. Brownfield only: run `requirements-from-code` with the BA, `write-adr` for existing
   decisions, and seed memory (§4).

## 2. ADRs — decisions go in a file, not in chat

`write-adr` writes `<adr_dir>/NNNN-<slug>.md`: context, the decision, the alternatives
rejected and why, the consequences, and its status (`Proposed` → `Accepted` → `Superseded by
NNNN`).

Write one when:
- the change makes a choice a future developer would otherwise reverse because the obvious
  approach looks better
- the choice crosses services or teams
- it touches identity, RBAC, tenancy, payments or data retention

ADRs are what make AI assistance safe in an old codebase. The agent reads them before changing
the area (the code-reviewer agent checks this), and a decision that exists only in someone's
memory is reversed by the first agent that finds a "simpler" approach.

On an existing system, record the decisions everyone already relies on first, with status
*Accepted (recorded retrospectively)*.

## 3. Threat model and high-risk review

`threat-model` writes `<planning_dir>/threat-model.md`:
- assets and trust boundaries
- STRIDE per boundary
- an OWASP Top 10 mapping
- findings ranked critical / high / medium / low, each with an owner

It is required when a change touches `high_risk_paths` or opens a new external surface (a new
endpoint, an integration, a file upload, a payment flow). Update it rather than rewriting it.

For every PR touching `high_risk_paths`:
- the `security-reviewer` agent's output is attached to the PR, and `story-complete` and
  `create-pr` insist on it
- a human code owner from security or the platform approves; branch policy enforces this
- you check that the security reviewer's "what I could not verify" list is acceptable, or
  becomes a follow-up story

## 4. Curating the agent's context

The agents are only as good as what they read on every session. Three files matter, and you
own their quality.

**`AGENTS.md`** (and `CLAUDE.md`, which imports it) is read on every session by every agent.
- Keep it **under ~150 lines**. Every line competes with every other line for the model's
  attention.
- Include only invariants that are expensive to get wrong and that the type system cannot
  express, each with its *why* in one line.
- Detail goes elsewhere: nested context files next to the code they describe, ADRs, and
  `docs/standards/`.

**Project memory** (`memory_file`) is append-only and dated, kept through the `remember`
workflow. Sections: *Decisions*, *Gotchas & Bugs*, *Patterns & Conventions*, *Domain*. The
*Gotchas* section is the most valuable thing in the whole setup: defects the project already
paid for, which an agent will reproduce unless told.

**Curate quarterly:**
- promote lasting gotchas into code comments or ADRs
- delete stale ones
- merge duplicates

A memory file nobody prunes becomes noise the agents learn to ignore.

**`docs/standards/`** holds the generated GIT, CODE and SECURITY standards. Edit them to match
the team. The fixed-point checks enforce the mechanical parts, and the documents explain the
rest.

## 5. Reviewing AI-heavy PRs

Your review differs from the developer's own. They checked the code against the criteria. You
check that it should exist in this shape:
- **Surplus.** Look for abstractions, flags and guards no criterion needs. The developer was
  meant to delete them; check that they did.
- **Pattern transplant.** Code copied from a feature whose rules differ. Tenancy is the classic
  case.
- **Decision drift.** A change that silently reverses an ADR. Either the ADR is superseded on
  purpose, or the change is wrong.
- **The "not verified" list.** Is what remains unverified acceptable for this risk level?

## 6. Rolling out the gates

| Sprint | `gate_mode` | You do |
|---|---|---|
| 1 | `observe` | read `.git/aidlc-audit.log` on a few machines at the retro: which gate would have fired, how often, and on what |
| 2 | `warn` | count approvals past the gates and ask why: a wrong config, or a habit to change? |
| 3+ | `enforce` | keep the dated-exemption path for genuine hotfixes; watch for exemptions becoming routine |

Fix false positives in `aidlc.yaml` (`source_extensions`, `protected_paths`,
`feature_source_pattern`), never by switching a guard off. A guard switched off "for now" is a
guard nobody remembers to switch back on. Platform can lock guards org-wide with
`AIDLC_LOCKED_GUARDS`.

### Roles

`role_mode` follows the same rollout: `warn` for a sprint, then `enforce`. You become the
architect when you run `aidlc init`. Add other architects to `architects:` in `aidlc.yaml` by PR.
A role is a setting on each PC, so also make the rules required reviews on `main`:
- architects own `docs/adr/`, threat models, designs and `aidlc.yaml`;
- developers own the source paths.

[ROLES.md](../ROLES.md) has the Azure DevOps, GitHub and GitLab settings.

## 7. Keeping the framework current

- `aidlc sync <repo>` after the team agrees to a new framework version. Read the CHANGELOG
  first.
- `aidlc doctor` after sync, and whenever "the hooks stopped working".
- When a gate is wrong for everyone, not just your repo, raise it against imark-aidlc rather
  than forking the script. Copies drift.
- When an agent vendor changes its hook format, the dispatcher tests catch it. Re-run
  `sh tests/run-all.sh` in the framework repo.
