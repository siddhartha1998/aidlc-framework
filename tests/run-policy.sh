#!/bin/sh
# run-policy.sh — org-wide locking: aidlc policy output, the org launcher, the machine lock file.
# usage: run-policy.sh <framework-root>
set -u
# Never touch this PC's real PATH, shell startup files or user variables from a test.
export AIDLC_NO_PATH=1 AIDLC_PATH_WINDOWS=no
FW=$(cd "$1" && pwd); A="$FW/bin/aidlc"; H="$FW/engine"
T=$(mktemp -d 2>/dev/null || echo "${TMPDIR:-/tmp}/aidlc-pol-$$"); mkdir -p "$T"
pass=0; fail=0
ok_() { pass=$((pass+1)); }
no_() { fail=$((fail+1)); echo "FAIL [$1] ${2:-}"; }
has() { if [ -e "$2" ]; then ok_; else no_ "$1" "missing ${2#$T/}"; fi; }
want() {  # want <name> <substring|EMPTY> <output>
  case "$2" in EMPTY) [ -z "$3" ] && ok_ || no_ "$1" "$(printf '%s' "$3" | cut -c1-160)" ;;
    *) case "$3" in *"$2"*) ok_ ;; *) no_ "$1" "want '$2' got: $(printf '%s' "$3" | cut -c1-160)" ;; esac ;; esac
}
FORCE='{"session_id":"p","tool_input":{"command":"git push --force origin main"}}'

# ---------------------------------------------------------------- 1. generated files
O="$T/org"
sh "$A" policy "$O" --agents claude,gemini,codex,cursor,copilot --lock "guard_destructive guard_protected" --min-gate enforce --home /opt/imark-aidlc >/dev/null 2>&1
has "policy.yaml"        "$O/imark-aidlc/policy.yaml"
has "claude managed"     "$O/claude/managed-settings.json"
has "gemini system"      "$O/gemini/settings.json"
has "codex system"       "$O/codex/hooks.json"
has "cursor enterprise"  "$O/cursor/hooks.json"
has "copilot user"       "$O/copilot/aidlc.json"
has "deploy README"      "$O/README.md"
grep -q '^locked_guards: guard_destructive guard_protected' "$O/imark-aidlc/policy.yaml" && ok_ || no_ "locks recorded"
grep -q '^min_gate_mode: enforce' "$O/imark-aidlc/policy.yaml" && ok_ || no_ "min gate recorded"
grep -q '/opt/imark-aidlc/engine/aidlc-org-hook.sh' "$O/codex/hooks.json" && ok_ || no_ "org launcher path"
if command -v node >/dev/null 2>&1; then
  for f in claude/managed-settings.json gemini/settings.json codex/hooks.json cursor/hooks.json copilot/aidlc.json; do
    node -e 'JSON.parse(require("fs").readFileSync(process.argv[1],"utf8"))' "$O/$f" 2>/dev/null && ok_ || no_ "valid JSON $f"
  done
fi

# ---------------------------------------------------------------- 2. org launcher
# a) a project that never ran aidlc init: the org hook runs the guardrails itself
P="$T/plain"; mkdir -p "$P"; git -C "$P" init -q
want "plain repo: org hook denies force push" '"permissionDecision":"deny"' \
  "$(printf '%s' "$FORCE" | CLAUDE_PROJECT_DIR="$P" sh "$H/aidlc-org-hook.sh" claude pre-shell 2>&1)"
# b) a project with its own hooks for this agent: the org hook steps aside (no double run)
Q="$T/adopted"; mkdir -p "$Q/.aidlc/hooks"; git -C "$Q" init -q
cp "$H"/*.sh "$Q/.aidlc/hooks/"; mkdir -p "$Q/.aidlc/hooks/adapters"; for a in claude cursor gemini; do cp "$FW/agents/$a/adapter.sh" "$Q/.aidlc/hooks/adapters/$a.sh"; done; printf 'agents: claude cursor\nwork_dir: docs/work\n' > "$Q/aidlc.yaml"
want "adopted repo: org hook steps aside" EMPTY \
  "$(printf '%s' "$FORCE" | CLAUDE_PROJECT_DIR="$Q" sh "$H/aidlc-org-hook.sh" claude pre-shell 2>&1)"
want "adopted repo, cursor: steps aside with valid JSON" '"permission":"allow"' \
  "$(printf '%s' '{"conversation_id":"c","command":"git push --force"}' | CURSOR_PROJECT_DIR="$Q" sh "$H/aidlc-org-hook.sh" cursor pre-shell 2>&1)"
# c) the agent is not registered by the project: the org hook runs the project's engine
want "adopted repo, unregistered agent: org hook runs" '"decision":"deny"' \
  "$(printf '%s' '{"tool_input":{"command":"git push --force origin main"}}' | GEMINI_PROJECT_DIR="$Q" CLAUDE_PROJECT_DIR="$Q" sh "$H/aidlc-org-hook.sh" gemini pre-shell 2>&1)"
# d) the project drops an agent from aidlc.yaml: the org hook takes over for it
printf 'agents: cursor\n' > "$Q/aidlc.yaml"; rm -rf "$Q/.git/aidlc-dedupe"
want "agent dropped by the project: org hook runs" '"permissionDecision":"deny"' \
  "$(printf '%s' "$FORCE" | CLAUDE_PROJECT_DIR="$Q" sh "$H/aidlc-org-hook.sh" claude pre-shell 2>&1)"

# ---------------------------------------------------------------- 3. machine lock file
L="$T/locked"; mkdir -p "$L"; git -C "$L" init -q
printf 'agents: claude\nguard_destructive: off\ngate_mode: observe\n' > "$L/aidlc.yaml"
want "project switched the guard off: allowed" EMPTY \
  "$(printf '%s' "$FORCE" | CLAUDE_PROJECT_DIR="$L" sh "$H/aidlc-hook.sh" claude pre-shell 2>&1)"
rm -rf "$L/.git/aidlc-dedupe"
want "machine lock overrides aidlc.yaml" '"permissionDecision":"deny"' \
  "$(printf '%s' "$FORCE" | AIDLC_POLICY_FILE="$O/imark-aidlc/policy.yaml" CLAUDE_PROJECT_DIR="$L" sh "$H/aidlc-hook.sh" claude pre-shell 2>&1)"
out=$(AIDLC_POLICY_FILE="$O/imark-aidlc/policy.yaml" sh "$A" doctor "$L" 2>&1)
want "doctor reports the machine policy" 'machine policy' "$out"
out=$(. "$H/aidlc-config.sh"; AIDLC_POLICY_FILE="$O/imark-aidlc/policy.yaml"; aidlc_load "$L"; printf '%s' "$AIDLC_GATE_MODE")
want "min_gate_mode raises observe to enforce" 'enforce' "$out"

# ---------------------------------------------------------------- 4. from the wizard
W="$T/wiz"; mkdir -p "$W"; git -C "$W" init -q; echo '{}' > "$W/package.json"
sh "$A" init "$W" --yes --structure single --agents claude,codex --org-policy --no-test >/dev/null 2>&1
has "wizard: org policy generated"      "$W/aidlc-org-policy/imark-aidlc/policy.yaml"
has "wizard: only the chosen agents"    "$W/aidlc-org-policy/codex/hooks.json"
[ ! -e "$W/aidlc-org-policy/gemini" ] && ok_ || no_ "wizard: unchosen agent skipped"

rm -rf "$T"
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
