# Roles: who may change what

Each person works in a project with one role. The role decides what that person's AI agent may
change, which workflows the agent runs for them, and what they may commit.

| Role | May change | May not change |
|---|---|---|
| **Architect** | everything | — |
| **Developer** | product code, test code, build files, CI/CD and deployment files, documents | architecture decisions |
| **QA** | test code; documents (test plans, bugs, sign-offs) | product code, architecture decisions |
| **BA** | documents (requirements, BRD/PRD, stories) | any code, architecture decisions |
| **PM / Scrum Master** | documents (plans, status reports) | any code, architecture decisions |
| **Release / Ops** | CI/CD and deployment files; documents (release plans, go-live checks, incidents) | product and test code, architecture decisions |

The file types:
- **Architecture decisions:** everything in `adr_dir`, every `*threat-model*.md`, a story's
  `design.md`, `design-*.md` in `planning_dir`, and `aidlc.yaml`.
- **CI/CD and deployment files:**
  - pipelines (`.github/workflows/`, `azure-pipelines*.yml`, `.gitlab-ci.yml`, `Jenkinsfile`, ...);
  - containers (`Dockerfile*`, `docker-compose*`);
  - infrastructure as code (`*.tf`, `*.bicep`);
  - Helm and Kubernetes (`Chart.yaml`, `kustomization.yaml`);
  - everything under `deploy/`, `deployment/`, `infra/`, `infrastructure/`, `k8s/`,
    `kubernetes/`, `helm/`, `charts/`, `terraform/`, `ansible/` and `pipelines/`.
- **Code:** files with a `source_extensions` extension, plus build files (`Makefile`, `*.sh`,
  `*.ps1`, `pom.xml`, `*.csproj`, `*.sln`, ...) outside those folders.
- **Test code:** code whose path matches `trace_test_globs`.
- **Documents:** everything else.

The workflows follow the same rules:
- **Architect** runs every workflow.
- **Developer** runs every workflow except the architect's (`write-design`, `review-design`,
  `tech-stack-decision`, `write-adr`, `threat-model`).
- **BA, QA, PM and Ops** run their own role's workflows. Everyone can run the shared ones
  (`aidlc`, `review-artifact`, `remember`, `map-codebase`).

**Pipeline files are a special case.** `.github/workflows/`, `azure-pipelines*.yml` and
`.gitlab-ci.yml` are guardrail files: no AI agent may change them, whatever the role, because the
pipeline runs the checks on the agent's own work. Ops (or a developer or architect) edits them
by hand, which the commit check allows, and the agent can draft the change for them to apply.
Dockerfiles, infrastructure as code and Helm/Kubernetes files have no such protection, so the
agent changes those for Ops directly.

## Who is the architect

The person who sets the project up with `aidlc init` becomes its architect automatically:
- init writes their git email into `aidlc.yaml` as `architects:`;
- init sets their role in that clone.

Only the emails in `architects:` can take the architect role. To add another architect, an
architect adds the email by pull request:

```yaml
architects: lead@company.com second.architect@company.com
```

## Choosing your role

Each teammate chooses a role once per clone, when they join:

```sh
aidlc join <project>              # asks for your role (architect is offered only if you are listed)
aidlc join <project> --role qa    # the same, without the question
aidlc role                        # show your role
aidlc role ba                     # change it
```

Where the role is stored:
- It is stored in the clone's git config (`aidlc.role`), never in the repository.
- In a workspace, it is set in the planning repo and in every part repo you have cloned.
- Someone who has not chosen yet counts as a **developer**, and the agent reminds them to run
  `aidlc join`.

Only **you** change your role, in your own terminal. The AI agent is refused every way of
changing it, so it cannot give itself more rights:
- `aidlc role <role>` and `aidlc join --role` (also as `sh .../aidlc` or `.aidlc\aidlc.cmd`)
- `git config aidlc.role ...`, `--unset`, `--edit`
- `git config user.email` / `user.name`: the architect role is granted by your git email
- writing to `.git/` (its `config` holds the role) with the edit tool or a shell command

Reading them (`aidlc role`, `git config aidlc.role`, `git config user.email`) is allowed.

## What to run next

When a workflow or a request that changed something is done, the agent ends its reply with
*Next steps*: the workflows your role runs, best fit first, each with a reason. Workflows for
other roles are named under *Hand over to*, so you know whom to ask. For example, after
`/implement`:

```
Next steps:
  /review-code - an independent look at the diff (recommended)
  /explain-change - walk through what was generated
  /document-change - the feature doc has not moved yet
  /story-complete - verify every criterion
```

A QA engineer who asks for a test fix sees `Hand over to: /story-complete (dev)` instead of a
developer command. The list comes from each workflow's `next:` line. The agent suggests; it
never runs the next workflow by itself.

## How strictly roles are checked

`role_mode` in `aidlc.yaml` sets how strictly roles are checked:

| `role_mode` | The agent, outside the role | A commit outside the role |
|---|---|---|
| `off` | no check (the default when the key is missing) | no check |
| `warn` | asks the person to approve; the workflow is named, not blocked | committed, with a warning |
| `enforce` | refused; the workflow is blocked | refused by the pre-commit hook |

`init` writes `enforce` for a new project and `warn` for an existing one. Start an existing
team on `warn`, check the warnings for a sprint, then switch to `enforce`.

Where the check happens:
- **The agent:** file edits, shell commands that write files, and the workflow named in the
  prompt (`/implement`, `/aidlc:implement`, "run the implement workflow").
- **Commits:** the pre-commit hook checks the staged files.
  - It skips merges, cherry-picks, reverts and rebases, because those bring in other people's
    reviewed work.
  - It skips nothing else.

## What roles do not guarantee, and what CI adds

The role is a setting on each person's PC, and a person can skip a git hook with
`--no-verify`. Roles keep each person's AI agent, and their everyday commits, inside their
role. **The guarantee is the pull request**, in two parts:

1. **CI checks the architect role** (`role-check.sh --ci`, `role_mode`). Every commit in the
   pull request that changes an ADR, a design, a threat model or `aidlc.yaml` must be authored
   by an email in `architects:`. The list is read from the target branch, so a pull request
   cannot add its own author. The other roles are each person's choice, so CI cannot check them.
2. **Required reviews.** A commit author can be set by anyone, so make architects approve
   those files as well:
   - **GitHub / GitLab:** `aidlc init` writes a `CODEOWNERS` file from `architects:` (ADRs,
     designs, threat models, `aidlc.yaml` and the guardrail files). Turn on *Require review
     from Code Owners* (GitHub branch protection) or *Code owner approval* (GitLab), or it
     only suggests reviewers. Add your own lines, for example `src/ @org/developers`.
   - **Azure DevOps:** Project settings → Repositories → Policies → branch `main`, under
     *Automatically included reviewers*: add the **Architects** group as *required*, with path
     filter `/docs/adr/*; */threat-model*.md; */design.md; /aidlc.yaml`, and the
     **Developers** group with your source paths (for example `/src/*`).

With these rules, a change outside a person's role cannot reach `main` unless someone in that
role has reviewed it, however it was made.
