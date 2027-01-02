#!/bin/sh
# run-all.sh — every framework test, self-contained (builds its own fixtures in a temp dir).
# Run before tagging a release:   sh tests/run-all.sh
set -u
# Never touch this PC's real PATH, shell startup files or user variables from a test.
export AIDLC_NO_PATH=1 AIDLC_PATH_WINDOWS=no
FW=$(cd "$(dirname "$0")/.." && pwd)
H="$FW/engine"
T=$(mktemp -d 2>/dev/null || echo "${TMPDIR:-/tmp}/aidlc-tests-$$"); mkdir -p "$T"
status=0
# run <cmd...>: show failures and the summary line, and keep the real exit status.
run() { out=$("$@" 2>&1); rc=$?; printf '%s\n' "$out" | grep -E "^(FAIL|     )|pass="; [ $rc -eq 0 ] || status=1; }
section() { printf '\n== %s\n' "$1"; }

section "syntax"
for f in "$H"/*.sh "$FW/bin/aidlc" "$FW"/standards/pre-commit "$FW"/standards/git/commit-msg "$FW"/install.sh "$FW"/agents/*/adapter.sh; do [ -f "$f" ] || continue; sh -n "$f" || { echo "syntax error: $f"; status=1; }; done
echo "ok"

section "bash-guard (service repo)"
sh "$FW/tests/fixture.sh" "$T/ws"
run sh "$FW/tests/run-bash-guard.sh" "$H" "$T/ws/backend" "$FW/tests/bash-guard.cases"

section "bash-guard cases through the dispatcher (fast paths change no decision)"
run sh "$FW/tests/run-bash-guard.sh" "$H" "$T/ws/backend" "$FW/tests/bash-guard.cases" dispatcher

section "bash-guard (planning workspace with nested repos)"
run sh "$FW/tests/run-bash-guard.sh" "$H" "$T/ws" "$FW/tests/bash-guard-workspace.cases"

section "intent-guard"
run sh "$FW/tests/run-intent-guard.sh" "$H/intent-guard.sh" "$FW/tests/intent-guard.cases"

section "trace-check (AC -> test plan -> test code)"
run sh "$FW/tests/run-trace.sh" "$H"

section "planning: attachments -> sources, BRD -> PRD -> backlog"
run sh "$FW/tests/run-plan.sh" "$H"

section "aidlc.yaml configuration"
run sh "$FW/tests/run-config.sh" "$H"

section "dispatcher: every agent dialect + guardrail switches"
run sh "$FW/tests/run-adapters.sh" "$H"

section "stack registry + code standard + git hooks"
[ -f "$FW/tests/run-stacks.sh" ] && run sh "$FW/tests/run-stacks.sh" "$FW"

section "org-wide policy: generated files, org launcher, machine lock file"
run sh "$FW/tests/run-policy.sh" "$FW"

section "components: only what a project chose; lightweight install fetches on demand"
run sh "$FW/tests/run-components.sh" "$FW"

section "board and repository: tracker, MCP configs, MCP tool guard, aidlc connect"
run sh "$FW/tests/run-connect.sh" "$FW"

section "enforcement add-ons + architect role: ready gate, design check, coverage, AI review, metrics"
run sh "$FW/tests/run-enforce.sh" "$FW"
section "plan gate: plan before code, approved by the person's prompt, only the planned files, CI"
run sh "$FW/tests/run-plan-gate.sh" "$FW"
section "pull-request checks: work item + commits + developer sign-off, architects in CI, CODEOWNERS"
run sh "$FW/tests/run-ci-checks.sh" "$FW"
section "git conventions: branch names (agent, pre-commit, CI) and commit messages, from aidlc.yaml"
run sh "$FW/tests/run-git-standard.sh" "$FW"
section "already set up: init re-run keeps the setup, aidlc join for teammates"
run sh "$FW/tests/run-join.sh" "$FW"
section "prompt scope: each gate only for its own case; the edit gates whatever the prompt said"
run sh "$FW/tests/run-prompt-scope.sh" "$FW"
section "roles: per person, by file kind and workflow; pre-commit role check; aidlc role / join"
run sh "$FW/tests/run-roles.sh" "$FW"
section "token economy and skills: compact prompt guidance, code map, coding-discipline skill per agent"
run sh "$FW/tests/run-economy.sh" "$FW"

section "installer: single, monorepo, workspace; every agent; standards; doctor; sync; self-test"
run sh "$FW/tests/run-init.sh" "$FW"

rm -rf "$T"
printf '\n== %s\n' "$([ $status -eq 0 ] && echo 'ALL PASSED' || echo 'FAILURES ABOVE')"
exit $status
