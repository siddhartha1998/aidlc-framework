# The AI-assisted SDLC — phases, roles, artifacts, gates

This is the contract every command, template, hook and guide in this framework follows. If a
command disagrees with this page, the command is wrong.

**One idea runs through all of it: AI drafts, a named person decides.** Every phase has an
owner who signs its output. The agent makes each phase cheaper; it never makes one optional.

---

## 1. Roles

| Role | Owns | Plugin | Never does |
|---|---|---|---|
| **BA / Product Owner** | the *what* and *why*: requirements, stories, acceptance criteria | `aidlc-ba` | decide *how* it is built |
| **Tech Lead / Architect** | the *how*: architecture, ADRs, threat model, high-risk review | `aidlc-dev` (design commands) | write criteria to fit the code |
| **Developer** | the code, its tests, its feature document, and the PR they sign | `aidlc-dev` | merge without their own review of AI output |
| **QA** | the proof: test plans, automation, bug intake, sign-off | `aidlc-qa` | rewrite criteria (they raise it with the BA) |
| **PM / Scrum Master** | flow: sprint plan, standup, status, retrospective, metrics | `aidlc-pm` | assign technical approach |
| **Release / Ops** | getting it to production safely and learning from incidents | `aidlc-ops` | release without a go-live checklist |
| **Everyone** | project memory, artifact review, "what do I do next" | `aidlc-core` | — |

A person may hold several roles; on a small team the developer is often BA and QA too. The
**gates check that an artifact exists, never who wrote it** — a gate only one role could open
turns that role into a queue, and a queued team routes around the process.

## 2. The phases

```
 0 Onboard ─► 1 Requirements ─► 2 Design ─► 3 Backlog & Plan ─► 4 Build ─► 5 Test ─► 6 Review & Merge ─► 7 Release ─► 8 Operate & Learn
                   BA            Tech Lead      BA + PM + QA        Dev        QA         Dev + Reviewer        Ops            Ops + PM + all
```

Phases 4 and 5 overlap: QA writes the test plan while the developer builds, from the same
criteria. The arrows are dependencies, not hand-offs that wait for a meeting.

| # | Phase | Owner | AI commands | Artifacts produced | Exit gate (who checks) |
|---|---|---|---|---|---|
| 0 | **Onboard** | Tech Lead | `aidlc init`, `aidlc doctor`, `/requirements-from-code` (existing code), `/map-codebase`, `/remember` | `aidlc.yaml`, `CLAUDE.md`, `memory.md`, `codemap.md`, pipeline | `aidlc doctor` clean (person) |
| 1 | **Requirements** | BA | `/import-sources`, `/write-brd`, `/write-prd`, `/review-artifact` | `planning/sources/` (`SRC-n`), `planning/brd.md` (`BR-n`), `planning/prd.md` (`FR-n`, `NFR-n`) | BRD and PRD review verdicts **READY**; `trace-check --plan` shows every BR covered and every requirement sourced |
| 2 | **Design** | Architect | `/write-design`, `/review-design`, `/tech-stack-decision`, `/write-adr`, `/threat-model` | `<ID>/design.md`, `adr/NNNN-*.md`, `planning/threat-model.md` | design READY; ADR *Accepted* for each significant decision; threat model for high-risk scope (enforced in CI by the design check) |
| 3 | **Backlog & Plan** | BA, PM, QA | `/refine-backlog`, `/write-story`, `/review-artifact`, `/test-plan`, `/sprint-plan` | `work/<ID>/story.md`, `work/<ID>/test-plan.md`, sprint plan | **Definition of Ready** (§4) |
| 4 | **Build** | Developer | `/start-work`, `/plan-change`, `/implement`, `/review-code`, `/debug`, `/explain-change`, `/document-change`, `/story-complete` | `<ID>/plan.md` (approved by the developer), code + tests, `docs/features/<area>.md`, Implementation record | plan approved before code (`plan_gate`); every AC met; developer review written (hooks enforce) |
| 5 | **Test** | QA | `/test-plan`, `/automate-tests`, `/trace-check`, `/raise-bug`, `/qa-signoff` | executed test plan, automated tests, `work/BUG-*/bug.md` | `/qa-signoff` verdict **PASS** |
| 6 | **Review & Merge** | Developer + reviewer | `/create-pr`, `code-reviewer` / `security-reviewer` agents | PR | CI green (fixed point 4), ≥1 human approval, security review on `high_risk_paths` |
| 7 | **Release** | Ops | `/release-plan`, `/go-live-check` | `releases/<version>.md` (notes, rollback, checklist) | go-live checklist **GO**, signed by a named person |
| 8 | **Operate & Learn** | Ops, PM, all | `/incident`, `/sprint-review`, `/status-report`, `/remember` | `incidents/<date>-*.md`, retro, memory entries | actions have owners; lessons are in `memory.md` |

`/aidlc` (in `aidlc-core`) answers "I'm a <role> and I'm about to <thing> — what do I run?"
from this table.

## 3. New project or existing project

| | New project (greenfield) | Existing project (brownfield) |
|---|---|---|
| Start | `aidlc init <repo>` → `gate_mode: enforce` | `aidlc init <repo>` → `gate_mode: observe` |
| Phase 1 | `/import-sources` + `/write-brd` + `/write-prd` from the BA brief and attachments | `/requirements-from-code` reverse-engineers a baseline PRD and feature map; the BA corrects it |
| Phase 2 | ADRs as decisions are made | `/write-adr` records the *existing* decisions first (status: Accepted, "recorded retrospectively") |
| Phase 3 | backlog from the PRD | only **new** work gets stories; nobody back-fills stories for shipped code |
| Gates | all on from day one | observe one sprint → read `.git/aidlc-audit.log` → `warn` → `enforce` |
| Memory | starts empty | seed it in week one: the traps the team already knows |

Never stop feature delivery to "adopt the framework". The brownfield path is: the next story
goes through the flow; the code that already exists does not.

## 4. Definition of Ready and Definition of Done

**Definition of Ready** — a story may enter a sprint when:
1. `work/<ID>/story.md` exists; sections 1–5 are written (not template text).
2. Section 3 has numbered `AC-n` criteria in Given/When/Then; **P1 stories have at least `p1_min_acs`** (default 3).
3. Section 4 (edge cases) has a row for empty data, permission denied, concurrency and upstream failure — or says why one does not apply.
4. "Out of scope" is not empty.
5. Dependencies and open decisions are named; none blocks the sprint.
6. `/review-artifact` verdict is **READY**, or **READY_WITH_FIXES** with every fix resolved.
7. It traces to a PRD requirement (`FR-n`) or names why it does not (tech debt, bug, compliance).
8. QA has read the criteria and can test each one (QA raises a criterion they cannot test).

9. The developer has approved the implementation plan (`<ID>/plan.md`, `approve plan`) before the agent writes code — required by `plan_gate`. (This is ready-to-build, checked when work starts, not when the story enters a sprint.)

**Definition of Done** — a story is done when:
1. Every `AC-n` is **met**, shown file-and-symbol in `/story-complete`.
2. Every `AC-n` is traced to a `TC-n` in `test-plan.md`, and P1 cases are automated and tagged `<ID>:AC-n` / `<ID>:TC-n` (`trace-check.sh --tests` passes).
3. Tests fail without the change (mutation-checked for the important ones).
4. The feature document's change-log entry is written (`/document-change`).
5. The Implementation record says what was **not** verified, and the **Developer review** field is filled by the developer, not the agent.
6. CI green; ≥1 human approval; `security-reviewer` output attached for `high_risk_paths`.
7. `/qa-signoff` verdict **PASS**.
8. Anything learned the hard way is in `memory.md` (`/remember`).

## 5. Traceability

One chain of ids from the business need to the line of test code:

```
SRC-2 (sources/, the BA's attachment)
   │
   ▼
BR-3  (brd.md)  ──►  FR-7  (prd.md, "Traces to: BR-3")  ──►  PAY-41 story.md  "Requirement: FR-7"
                                      AC-1, AC-2, AC-3
                                         │
                                         ▼
                                  test-plan.md   | TC-1 | AC-1 | ... |
                                                 | TC-2 | AC-2, AC-3 | ... |
                                         │
                                         ▼
                                  test code      // PAY-41:TC-2   or   [Trait("AC","PAY-41:AC-2")]
```

`trace-check.sh --plan` walks the top half (source → BR → FR → story); `trace-check.sh`
walks the bottom half (AC → TC → test code). They run in `/trace-check`, `/qa-signoff`, `/story-complete` and CI
(`trace_mode: off | warn | enforce`).

## 6. Shared vocabulary

**Work-item types and branch prefixes** (the hooks read these; see `issue-type.sh`)

| Type | Branch | Needs before code | Owes afterwards |
|---|---|---|---|
| Epic | `epic/` | — no code at all | — |
| Story / Task / Sub-Task | `feature/` `task/` `subtask/` | `story.md` with `AC-n` | feature-doc change-log |
| Bug | `bugfix/` `fix/` `hotfix/` | `bug.md` with observed behaviour | RCA + feature doc |
| Improvement | `refactor/` `docs/` `test/` `chore/` | nothing | existing doc updated |
| Research | `spike/` | `research.md` with the question | findings |

Branch name: `<prefix>/<ID>-<slug>`, e.g. `feature/12345-refund-api`, `bugfix/BUG-0007-safari-login`.
The allowed prefixes are `branch_prefixes` in `aidlc.yaml` ([CONFIGURATION.md §4](CONFIGURATION.md#4-work-items-and-branches)).

**Status** — Azure DevOps owns the work-item state. The repository owns the *decisions* (stories,
criteria, ADRs, test plans). Do not keep a second status tracker in the repo: two trackers
disagree within a sprint. The one exception is the story's **Readiness** field
(`draft` → `ready`), because it is a property of the document, not of the work.

| ADO state | Meaning here |
|---|---|
| New | backlog; story may be `draft` |
| Approved / Ready | story `ready` — passed Definition of Ready |
| Active / Committed | in sprint, on a branch |
| Resolved | PR merged, awaiting QA sign-off |
| Closed / Done | Definition of Done met |
| Removed | descoped (reason in the work item) |

**Review verdicts** (artifacts): `READY` · `READY_WITH_FIXES` · `NOT_READY`.
**Finding severity** (artifacts and code): `BLOCKER` · `MAJOR` · `MINOR` · `NIT`.
**Security severity**: `critical` · `high` · `medium` · `low`.
**Incident severity**: `SEV1` (outage / data or money at risk) · `SEV2` (major feature down) · `SEV3` (degraded, workaround) · `SEV4` (cosmetic).
**Test case type**: `happy` · `negative` · `edge` · `boundary` · `security` · `regression`.

## 7. Where artifacts live

Paths are relative to the planning root (`planning_root` in `aidlc.yaml`). Defaults shown; a
project changes them in `aidlc.yaml`, never in a command file.

| Artifact | Default path | `aidlc.yaml` key | Template |
|---|---|---|---|
| Requirement sources (`SRC-n`) | `docs/planning/sources/` (+ `index.md`) | `planning_dir` | generated by `extract-text.sh` |
| BRD (business requirements) | `docs/planning/brd.md` | `planning_dir` | `brd-template.md` |
| PRD (product requirements) | `docs/planning/prd.md` | `planning_dir` | `prd-template.md` |
| Architecture overview | `docs/planning/architecture.md` | `planning_dir` | — |
| Threat model | `docs/planning/threat-model.md` | `planning_dir` | `threat-model-template.md` |
| ADRs | `docs/adr/NNNN-<slug>.md` | `adr_dir` | `adr-template.md` |
| Story / bug / spike | `docs/work/<ID>/story.md` · `bug.md` · `research.md` | `work_dir` | `story-` `bug-` `research-template.md` |
| Test plan | `docs/work/<ID>/test-plan.md` | `work_dir` | `test-plan-template.md` |
| Artifact review | `<artifact-dir>/review.md` or `docs/work/<ID>/review.md` | — | `review-template.md` |
| Feature document | `docs/features/<area>.md` | `feature_doc_path` | `feature-doc-template.md` |
| Sprint plan / review | `docs/planning/sprints/<sprint>.md` | `planning_dir` | `sprint-template.md` |
| Release plan + notes | `docs/releases/<version>.md` | `release_dir` | `release-template.md` |
| Incident / postmortem | `docs/incidents/<YYYY-MM-DD>-<slug>.md` | `incident_dir` | `incident-template.md` |
| Project memory | `docs/memory.md` | `memory_file` | `memory-template.md` |

A multi-repo product (one planning repo, several service repos, the DataPlane layout) sets
`planning_root: ..` in each service and keeps every path above in the planning repo, except
feature documents, ADRs for one service, and code — those stay with the service.

## 8. The enforcement layers (unchanged from v0.2)

| Layer | Binds | Bypassable? |
|---|---|---|
| A. Org policy (machine `policy.yaml` + org hook configs, `aidlc policy`) | every agent | no |
| B. Guardrails (`.aidlc/hooks/` via each agent.s hook config) | the agent | no, where locked by A |
| C. Project context (`CLAUDE.md`, `aidlc.yaml`, ADRs, memory) | everyone's agent | it's the team's |
| D. Pre-commit + CI + branch policy | everyone | pre-commit yes (`--no-verify`, denied to the agent); **CI no** |

Process gates (story before code, document after) bind **the agent only**. A developer typing
code by hand is never blocked by process — only by the code and security standards, which bind
everyone. Git cannot tell generated code from typed code, so a process gate at commit time
would stop the person, not the agent.
