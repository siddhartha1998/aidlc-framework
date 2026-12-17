---
description: Open the pull request for the current branch — Azure DevOps, GitHub or GitLab — only after the developer's review is recorded, with the work item linked and an honest "not verified" section.
role: dev
next: fix-build qa-signoff
phase: 6
---

Open the pull request for the current branch, once the work is actually finished.

Run this after `/story-complete`. If it reported any acceptance criterion as **not met**, stop and
say so instead — a PR raised against unmet criteria wastes a reviewer's afternoon.

---

## Step 0 — Check the developer has reviewed it

Read the **Developer review** and **Reviewed by** fields in the Implementation record of
`<planning_root>/<work_dir>/<ID>/story.md` (or bug.md). **If either is empty, stop.** Say so:

> The Implementation record has no developer review. You sign this PR, not me — and "the AI
> wrote it" is not an answer to a reviewer's question. Run `/explain-change` if it helps, read the
> diff, then write what you checked into the Implementation record.

Do not write that field yourself, do not paraphrase your own self-review into it, and do not offer
to. Your review checks the code against the criteria; theirs decides whether the code should exist
and whether they can defend it.

## Step 1 — Check the work is finished

```sh
sh .aidlc/hooks/doc-check.sh
git status --short
```

Everything documented and committed. If doc-check reports an outstanding area, run
`/document-change` first. If there are uncommitted changes, show them and ask — do not commit on
the person's behalf without saying exactly what you are committing.

## Step 2 — Work out where the PR goes

Read `aidlc.yaml` (`ado_org`, `ado_project`, `default_branch`, `high_risk_paths`). Detect the
platform from the remote:

```sh
git remote get-url origin
```

| Remote contains | Platform | CLI |
|---|---|---|
| `dev.azure.com` or `visualstudio.com` | Azure DevOps | `az repos` (with the `azure-devops` extension) |
| `github.com` (or a GitHub Enterprise host) | GitHub | `gh` |
| `gitlab` | GitLab | `glab` |

**How to reach it** (`connect` in `aidlc.yaml`): with `mcp` or `both`, and the platform's MCP
tools in this session (server `azure-devops`, `github` or `gitlab`), create the PR with them
(`repo_create_pull_request`, `create_pull_request`, `create_merge_request`). Otherwise use the
CLI. Either way it runs under the person's own sign-in. If neither is signed in, tell them to run
`aidlc connect`; never ask for a token. The push itself is always `git push`.

Check the CLI is installed and signed in before relying on it. **Target branch**: `default_branch`
from `aidlc.yaml`, else detect it (`git symbolic-ref --short refs/remotes/origin/HEAD`). If it is
ambiguous — repositories often have release or stable branches as well — ask. A feature targeted
at a release branch is a mess to unpick after review has started.

| PR field | From |
|---|---|
| Work-item id | the **Tracker item** row of the story (or bug). Branch policies often require a linked item — if the row is empty, ask for the number rather than guessing or omitting it |
| Title | `<type>(<ID>): <what changed>` |
| Body | built from the description file — below |

## Step 3 — Push

```sh
git push -u origin <branch>
```

## Step 4 — Create the PR

Body, built from the description — never invented:

```
## What changed
<behaviour, not file names>

## Acceptance criteria
- AC-1 <met / how / test>
- AC-2 <met / how / test>

## Tested
<what ran, and what it proved; trace-check result>

## Security
<security-reviewer summary if high_risk_paths were touched, else "no high-risk paths">

## Not verified
<the honest list - this is the section reviewers actually need>

Work item: <planning path>/<ID>/story.md
```

For a **Bug**, replace the criteria section with the root cause from section 6 of `bug.md` and what
now stops it recurring.

- **Azure DevOps**: `az repos pr create --organization <ado_org> --project <ado_project> --repository <repo> --source-branch <branch> --target-branch <target> --title "<title>" --description "<body>" --work-items <tracker id>`
- **GitHub**: `gh pr create --base <target> --head <branch> --title "<title>" --body "<body>"` (reference the issue as `#<id>` or `AB#<id>` for Azure Boards in the body)
- **GitLab**: `glab mr create --target-branch <target> --source-branch <branch> --title "<title>" --description "<body>"`

Do not add reviewers unless the person named them. Do not set auto-complete / auto-merge unless
they asked — it merges the moment policies pass, which is not a decision to make for someone else.

## Step 5 — Report

Print the PR URL. Say explicitly that the story is not done until the PR merges and QA signs off,
and repeat the *not verified* list — it is the part most likely to be skimmed and most likely to
matter.

If the CLI is not signed in or fails, print the push result and the platform's "create pull
request" URL for the branch so the person can open it in the browser — the work is pushed either
way, and that is the part that would have been lost.

```
Next: request review on <PR URL> - <N> criteria met, <what is unverified>
```
