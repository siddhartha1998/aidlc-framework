# Release / Ops guide — shipping safely, learning from incidents

**Audience: release managers, DevOps and on-call engineers.** You own getting a release to
production safely, the go/no-go, and turning incidents into lessons the next release benefits
from.

Workflow names below are agent-neutral. Run them as follows:
- `/release-plan` in Claude Code and Cursor
- `/release-plan` in Antigravity CLI (`/aidlc:release-plan` in legacy Gemini CLI)
- the `release-plan` prompt in Copilot
- in Codex or any other agent, say "run the release-plan workflow"

---

## 1. What you own

| Artifact | Default path | Workflow |
|---|---|---|
| Release plan + release notes | `<release_dir>/<version>.md` | `release-plan` |
| Go-live checklist and the GO / NO-GO | same file, *Go-live* section | `go-live-check` |
| Incident record + postmortem | `<incident_dir>/<YYYY-MM-DD>-<slug>.md` | `incident` |
| Lessons for every future agent session | `memory_file` | `remember` |
| The pipeline itself (fixed point 4) | `azure-pipelines.yml` / `.github/workflows/` / `.gitlab-ci.yml` | `aidlc init` generates it; you own it after |

The agent **cannot** edit pipeline files, deploy configs under `protected_paths`, or
`aidlc.yaml`. It must ask before cloud CLIs (`az`, `kubectl`, `terraform`, `helm`), and the
destructive guard refuses `terraform destroy`, database drops, force pushes and similar. Agents
that cannot ask refuse instead. Production changes are made by a person, with the agent's help
in drafting them.

## 2. Release plan: `release-plan <version>`

It gathers everything between the last release tag and the release branch, and writes:
- **What is in it**: every merged PR and its work item, grouped by feature, in user terms.
  Anything without a linked work item is listed separately, because someone has to explain it.
- **Release notes**: for users and support. Behaviour changes, not file names.
- **Risk**: changes touching `high_risk_paths`, database migrations, config or feature-flag
  changes, new external dependencies, and the union of every story's **"not verified"** list.
  That union is the honest risk register for the release.
- **Deployment steps**: order, migrations (forward-only? reversible?), config changes, and who
  runs each step.
- **Rollback plan**: how to go back, how long it takes, and **what cannot be rolled back**
  (data migrations, sent messages, settled payments). If the answer is "it can't", say so
  before go-live, not during.
- **Verification after deploy**: smoke checks, dashboards and alerts to watch, and for how long.

Versioning is semver. Tag the release from the merged commit, and sign tags where the platform
supports it (see `docs/standards/GIT-STANDARD.md`).

## 3. Go-live: `go-live-check <version>`

It runs the checklist and gives **GO** or **NO-GO** with evidence for each item:

| Check | Evidence |
|---|---|
| Every story in the release meets the Definition of Done | QA sign-off PASS on each; no open BLOCKER/MAJOR findings |
| CI green on the release commit | pipeline run link |
| Trace check clean (or gaps explicitly accepted) | trace-check output |
| No high/critical dependency vulnerabilities | CI dependency scan |
| Security review attached for `high_risk_paths` changes | PR links |
| Migrations rehearsed on a production-like copy | who, when, how long it took |
| Rollback plan written and feasible | the release plan section |
| Monitoring and alerts in place for new behaviour | dashboard / alert names |
| On-call knows it is happening | name, time |
| Change approval (CAB / environment approval) | approver |

**A named person signs GO.** The workflow recommends a verdict and never decides it. A NO-GO
names exactly what blocks it and who can clear it. In Azure DevOps, the environment approval is
where that signature lives.

## 4. Incidents: `incident`

During an incident, fix first and write later. Open the record early, though, and keep a
timeline as you go: the agent can maintain it from what you paste in.

| Severity | Meaning |
|---|---|
| SEV1 | outage, or data or money at risk |
| SEV2 | a major feature down |
| SEV3 | degraded, a workaround exists |
| SEV4 | cosmetic |

The record (`<incident_dir>/<date>-<slug>.md`) has:
- summary, severity and impact: who, how many, for how long, and money or data affected
- **timeline**: detected, acknowledged, mitigated, resolved, in UTC
- detection: how we found out, and whether a customer told us first
- **root cause**: the *why*, using the same RCA discipline as a bug. Not "the service crashed"
  but why it crashed and why that was possible.
- why it was not caught: tests, review, monitoring?
- **actions**, each with an owner and a due date:
  - a test, an alert, a guard or a constraint
  - never "be more careful"
- **lessons**: anything an agent or a person should know next time goes into project memory
  (`remember`, under *Gotchas & Bugs*). That is how the next agent session avoids repeating it.

Blameless means the record names systems and decisions, not culprits. People make the mistakes
that systems allow; the actions change the system.

A **secret leak** is always at least SEV2:
1. Rotate first.
2. Then remove the secret from the code.
3. Then check access logs.

Purging git history is a last step, done by a person, and it does not un-leak anything.

## 5. Pipelines and fixed point 4

`aidlc init` generated the pipeline steps for your CI provider:
- security standard on the PR diff
- secret scan on the PR commits and the tree
- dependency scan per stack (for example `dotnet list package --vulnerable`, `npm audit`,
  `pip-audit`, `govulncheck`, `cargo audit`)
- code standard per stack
- trace check
- vendored-engine drift check against `.aidlc/VERSION`

They only bind if the pipeline is a **required** check in branch policy. Confirm that once per
repository ([ADOPTION.md §6](../ADOPTION.md#6-branch-policy-fixed-point-4-is-only-binding-if-ci-is-required)).
Changes to pipeline files need Platform review; CODEOWNERS or required reviewers enforce this.

## 6. What you do not own

The release contents (the PM and BA decide scope), the code fixes (developers), or the QA
verdict. You own whether it is safe to ship *now*, and how fast you can undo it if it is not.
