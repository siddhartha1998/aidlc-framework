# Contributing to aidlc

Thank you for helping. aidlc is used by teams in different organizations, in many languages and
with many AI coding agents, so a change here reaches a lot of repositories. This page says how
to make a change that is easy to review and safe to release.

## Before you start

- **Open an issue first** for anything bigger than a typo: a new guardrail, a new agent, a new
  stack, or a change to what a gate allows or refuses. A short discussion saves a rejected PR.
- **Bugs:** say which agent and OS, the `aidlc version`, what you ran, what you expected and
  what happened. `aidlc doctor .` and `.git/aidlc-audit.log` usually show why a gate fired.
- **Security issues:** do not open a public issue. Contact the maintainers privately.

## Set up

```sh
git clone https://github.com/siddhartha1998/aidlc-framework.git
cd aidlc-framework
sh bin/aidlc path        # makes `aidlc` a command (open a new terminal afterwards)
aidlc version
```

You need Git and a POSIX shell (Git Bash on Windows). The engine is POSIX `sh`, `awk` and `git`
only: no `jq`, `node` or `python`, because a backend developer's PC may have none of them.

## Make the change

| You are changing | Where | Also update |
|---|---|---|
| A guardrail or gate | `engine/*.sh` | its test cases in `tests/`, `docs/CONFIGURATION.md` if a key changes |
| How one AI agent is wired | `agents/<name>/adapter.sh` | `tests/run-adapters.sh`, `docs/AGENTS.md` |
| A new AI agent | `agents/<name>/` | [docs/AGENTS.md §5](docs/AGENTS.md#5-adding-a-new-agent) |
| A language or framework | `stacks/<name>/stack.conf` (one file, no script changes) | [stacks/README.md](stacks/README.md), `stacks/index.txt` |
| A workflow (role command) | `processes/<role>/commands/*.md` | the role's guide in `docs/guides/` |
| The setup wizard | `bin/aidlc` | `tests/run-init.sh`, `docs/ADOPTION.md` |
| A standard or template | `standards/`, `processes/*/templates/` | nothing generated in projects changes until they re-run `aidlc init` |

Rules that keep the framework trustworthy:

- **Never loosen a guardrail silently.** A key missing from an older `aidlc.yaml` must keep the
  old behaviour. A new gate is switched on by the project (in `aidlc.yaml`), never by an upgrade.
- **Hooks must be fast.** They run on every agent tool call, and on Windows each extra process
  costs about 30 ms. Prefer shell built-ins over a pipeline.
- **One engine for every agent.** Agent differences belong in `agents/<name>/adapter.sh`, not in
  the engine.
- **The agent must not be able to switch a check off.** Anything that records a person's approval
  is written by the prompt hook or by the person, never by an agent edit.

## Test it

```sh
sh tests/run-all.sh
```

It builds its own fixtures in a temporary folder and must end with `ALL PASSED`, **on Linux and
on Windows Git Bash**. A change to a hook or an adapter needs new or updated test cases: a
guardrail without a test is a guardrail that will quietly stop working.

## Commit and open a pull request

This repository follows its own Git standard:

- **Branch:** `<prefix>/<slug>` in lower case with hyphens, for example `feature/plan-gate-ci`,
  `fix/windows-crlf-hooks`, `docs/contributing-guide`.
- **Commit:** `<type>(<scope>): <subject>`, with an issue number at the end when there is one:
  `fix(bash-guard): allow git switch -c with a valid name (#42)`.
  Types: `feat` `fix` `refactor` `perf` `test` `docs` `build` `ci` `chore` `revert` `style`.
- **Pull request:** what changed and why, how you tested it (Linux, Git Bash or both), and what
  you did not verify. Keep it small: one behaviour change per PR.

Every PR is reviewed by a maintainer plus one other reviewer, and `tests/run-all.sh` must pass.

## Releases

- Versions follow [semver](https://semver.org). A release gets a `vX.Y.Z` tag, `VERSION` is
  bumped, and [CHANGELOG.md](CHANGELOG.md) says what changed, why, and what an existing project
  must do (usually `aidlc sync`, sometimes a new `aidlc.yaml` key).
- Projects move to a new version on purpose with `aidlc sync`. Their CI fails if the vendored
  `.aidlc/` differs from the version they pin.
