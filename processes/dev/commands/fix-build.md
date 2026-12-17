---
description: A pipeline failed — pull the failed run's logs from Azure Pipelines, GitHub Actions or GitLab CI under your own sign-in, find the root cause, classify it, reproduce it locally and fix it on the branch.
role: dev
next: create-pr story-complete
phase: 5
argument-hint: "[run id | PR number | branch]  (default: the latest failed run of the current branch)"
---

Diagnose a red build from its evidence, not from a guess. Most failures are one of a handful of
kinds; naming the kind first decides who fixes it and how.

**Never weaken the build to make it green.** Do not skip, delete or loosen a failing test, lower
`coverage_min`, switch an AIDLC check to `warn`, add `continue-on-error`, or edit the pipeline file
— the pipeline files are protected, and the agent may not change its own guardrails. If the
pipeline itself is wrong, say exactly what to change and let a person make it.

---

## Step 1 — Find the failed run

Read `aidlc.yaml` (`tracker`, `connect`, `ado_org`, `ado_project`, `build_cmd`, `test_cmd`,
`coverage_mode`). Platform from `git remote get-url origin`, as in `/create-pr`.

With `connect: mcp` or `both` and the platform's MCP tools in this session, use them
(Azure DevOps `pipelines` tools: list runs / get build log; GitHub: list workflow runs / get job
logs; GitLab: pipeline and job tools). Otherwise the CLI, signed in as the person
(`aidlc connect` if not):

| Platform | Latest failed run on this branch | Failed logs |
|---|---|---|
| Azure DevOps | `az pipelines runs list --branch <branch> --status completed --result failed --top 1 -o table` | `az pipelines runs show --id <id>`, then `az devops invoke --area build --resource timeline --route-parameters project=<project> buildId=<id>` for the failed records and `az devops invoke --area build --resource logs --route-parameters project=<project> buildId=<id> logId=<logId>` for each failed record's log |
| GitHub | `gh run list --branch <branch> --status failure --limit 1` | `gh run view <id> --log-failed` |
| GitLab | `glab ci list --status failed --per-page 1` | `glab ci trace <job-id>` (the failed jobs from `glab ci view <pipeline-id>`) |

Read only what you need: the failed step's log, from the first error upward to its cause. Note the
run id, commit, step and the first real error line.

## Step 2 — Classify

| Kind | Typical evidence | Who fixes |
|---|---|---|
| **Code** | compile error, type error, lint/format (`AIDLC: code standard`) | the branch — you, here |
| **Test** | an assertion fails; reproduces locally | the branch — fix the code, or the test if the test is wrong (say which and why) |
| **Flaky** | passes on re-run; timing, order, network, shared state | the branch, after proving it flaky (re-run once); record it with `/remember` |
| **AIDLC gate** | `security standard`, `secret scan`, `trace`, `design`, `coverage`, `AI code review` | the branch: do what the message says (an ADR, a test, the secret removed and rotated) |
| **Dependency** | restore/install fails, a vulnerable package (`dependency scan`) | upgrade the package; a person decides if no fix exists |
| **Environment** | agent image, missing SDK, service connection, quota, expired secret | a person — the pipeline or its environment; do not change it |

A leaked secret is never "fixed" by deleting the line: it must be **rotated** by its owner. Say so.

## Step 3 — Reproduce locally

Run the same command the failed step ran (`build_cmd`, `test_cmd`, or the AIDLC check, e.g.
`sh .aidlc/hooks/code-standard.sh --diff origin/<target>`), on the same commit. A failure you cannot
reproduce is not yet understood: compare runtimes, SDK versions and environment variables with the
pipeline before changing code.

## Step 4 — Fix

Change the smallest thing that removes the cause, on the branch. The usual gates still apply:
the story's acceptance criteria, the code and security standards. A **build fix branch with no
story** needs a dated `.aaid-story` exemption written by a person (`fix/<ID>-...` or the exemption
— see the story gate's message). Re-run the reproducing command until it passes, then the full
`test_cmd`.

## Step 5 — Report and re-run

```
Run <id> (<step>) failed: <kind> - <root cause in one sentence>
Fix: <what changed, file:line>   Verified locally: <command> passed
Not verified: <what only the pipeline can show>
Next: commit and push - the pipeline re-runs on the PR   |   <person>: <environment change needed>
```

Re-running the pipeline without a change (`az pipelines run`, `gh run rerun --failed`,
`glab ci retry`) is only for a proven flaky failure, and the guardrails ask the person first.
