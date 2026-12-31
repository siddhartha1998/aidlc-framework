#!/bin/sh
# run-plan-gate.sh — the implementation-plan gate (plan_gate):
#   no plan / a draft / an incomplete plan -> no generated code; the person approves by prompt
#   ("approve plan"), never the agent; code only in the files the plan lists; any change to the
#   plan withdraws the approval; modes off/observe/warn/enforce; bugs need a plan, improvements and
#   exemptions do not; roles; the prompt reminder; CI (work-item-check); init and sync wiring.
# usage: run-plan-gate.sh <framework-root>
set -u
# Never touch this PC's real PATH, shell startup files or user variables from a test.
export AIDLC_NO_PATH=1 AIDLC_PATH_WINDOWS=no
FW=$(cd "$1" && pwd); A="$FW/bin/aidlc"; H="$FW/engine"
T=$(mktemp -d 2>/dev/null || echo "${TMPDIR:-/tmp}/aidlc-plangate-$$"); mkdir -p "$T"
pass=0; fail=0
check() {  # check <name> <substring | !substring | EMPTY> <output>
  case "$2" in
    EMPTY) ok=no; [ -z "$3" ] && ok=yes ;;
    !*) ok=yes; case "$3" in *"${2#!}"*) ok=no ;; esac ;;
    *) ok=no; case "$3" in *"$2"*) ok=yes ;; esac ;;
  esac
  if [ "$ok" = yes ]; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL [$1] want '$2' got: $(printf '%s' "$3" | tr '\n' '|' | cut -c1-300)"; fi
}
ok_()  { pass=$((pass+1)); }
no_()  { fail=$((fail+1)); echo "FAIL [$1] ${2:-}"; }
grepf(){ if grep -q -E -- "$2" "$3" 2>/dev/null; then ok_; else no_ "$1" "/$2/ not in ${3#$T/}"; fi; }
hook() { printf '%s' "$3" | CLAUDE_PROJECT_DIR="$R" sh "$H/aidlc-hook.sh" "$1" "$2" 2>&1; }
fresh() { rm -rf "$R/.git/aidlc-dedupe" "$R/.git/aidlc-cache"; }
G() { git -C "$R" -c core.hooksPath=/dev/null -c user.name="Dana Dev" -c user.email=dana@example.com "$@"; }
edit()   { fresh; hook claude pre-edit "{\"session_id\":\"s1\",\"cwd\":\"$R\",\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"$1\",\"old_string\":\"a\",\"new_string\":\"b\"}}"; }
prompt() { fresh; hook claude prompt "{\"session_id\":\"s1\",\"cwd\":\"$R\",\"prompt\":\"$1\"}"; }
mode()   { sed -i.bak "s/^plan_gate:.*/plan_gate: $1/" "$R/aidlc.yaml"; }

R="$T/repo"; mkdir -p "$R/src/orders" "$R/docs/work/PAY-1" "$R/docs/templates"
git -C "$R" init -q; git -C "$R" symbolic-ref HEAD refs/heads/main
git -C "$R" config user.name "Dana Dev"; git -C "$R" config user.email dana@example.com
cat > "$R/aidlc.yaml" <<'EOF'
work_dir: docs/work
templates_dir: docs/templates
id_regex: [A-Z]+-[0-9]+
id_shape_types: no
source_extensions: cs ts
feature_source_pattern:
plan_gate: enforce
EOF
cp "$FW/processes/core/templates/plan-template.md" "$R/docs/templates/"
printf '# PAY-1\n## 3. Acceptance criteria\n- **AC-1**: **Given** a paid order, **When** refunded, **Then** the balance is restored.\n## 4. Edge cases\n' > "$R/docs/work/PAY-1/story.md"
echo x > "$R/README.md"; G add -A; G commit -qm "chore: start"; G checkout -qb feat/PAY-1-refund
PLAN="$R/docs/work/PAY-1/plan.md"
SRC="$R/src/Refund.cs"

write_plan() {  # write_plan [extra file entry] : a complete plan
  cat > "$PLAN" <<EOF
# PAY-1 — Implementation plan

## 1. Goal and scope

Refund a paid order in one call and restore the balance; covers AC-1. Budget 200 ms p95.

## 2. Options considered

### Option A — one batched query

- **How it works**: load the order and its lines with one query, refund in a transaction
- **Performance**: O(n) in the order lines, one round trip over List<OrderLine>
- **Scalability**: linear; no locks beyond the order row
- **Maintainability**: follows the existing repository pattern
- **Risk**: low

### Option B — per-line refund calls

- **How it works**: call the payment provider per line
- **Performance**: n round trips
- **Scalability**: degrades at 10x lines; rate limits
- **Maintainability**: more code
- **Risk**: partial refunds on failure

## 3. Chosen approach and why

Option A: one round trip and one transaction keep the refund atomic and fast at any order size.

## 4. Files to change

- \`src/Refund.cs\` — change: batch the lookup
- \`src/orders/\` — new order helpers
${1:+- \`$1\` — change}

## 5. Tests

- AC-1 -> tests/RefundTests.cs proves the balance is restored

## 6. Risks, rollback and what is not covered

Revert the commit; no migration.

## 7. Approval

- **Plan approved by**:
- **Plan fingerprint**:
EOF
}

# ================================================================ 1. before approval
check "no plan -> deny"                    'no implementation plan'      "$(edit "$SRC")"
check "no plan -> names plan-change"       'plan-change workflow'        "$(edit "$SRC")"
check "docs still writable without a plan" EMPTY                         "$(edit "$R/docs/notes.md")"
check "the plan itself is writable"        EMPTY                         "$(edit "$PLAN")"
cp "$FW/processes/core/templates/plan-template.md" "$PLAN"
check "template plan -> not approved"      'not approved yet'            "$(edit "$SRC")"
check "template plan -> lists what is missing" 'at least two genuinely different approaches' "$(edit "$SRC")"
check "prompt reminder: plan is a draft"   '[plan gate]'                 "$(prompt 'add the refund endpoint')"
check "prompt next step: plan-change"      'plan-change'                 "$(prompt 'add the refund endpoint')"
check "incomplete plan cannot be approved" 'can not be approved yet'     "$(prompt 'approve plan')"
check "incomplete approval blocks the prompt" '"decision":"block"'       "$(prompt 'approve plan')"
grepf "incomplete approval writes nothing" '^- \*\*Plan approved by\*\*:$' "$PLAN"

# ================================================================ 2. the agent cannot approve
write_plan
check "agent writes Plan approved by -> deny" 'person typing approve plan' "$(fresh; hook claude pre-edit "{\"session_id\":\"s1\",\"cwd\":\"$R\",\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"$PLAN\",\"old_string\":\"- **Plan approved by**:\",\"new_string\":\"- **Plan approved by**: Dana\"}}")"
check "agent writes Plan fingerprint -> deny" '"permissionDecision":"deny"' "$(fresh; hook claude pre-edit "{\"session_id\":\"s1\",\"cwd\":\"$R\",\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$PLAN\",\"content\":\"# x\\n- **Plan fingerprint**: abc123\\n\"}}")"
check "codex patch approving -> deny"   '"permissionDecision":"deny"'     "$(fresh; hook codex pre-edit "{\"session_id\":\"s1\",\"cwd\":\"$R\",\"tool_name\":\"apply_patch\",\"tool_input\":{\"command\":\"*** Begin Patch\\n*** Update File: docs/work/PAY-1/plan.md\\n@@\\n-- **Plan approved by**:\\n+- **Plan approved by**: Dana\\n*** End Patch\"}}")"
check "complete draft is still refused"    'not approved yet'            "$(edit "$SRC")"
# a plan that only SAYS approved (written outside the prompt) is not approved on this clone
sed -i.bak 's/^- \*\*Plan approved by\*\*:$/- **Plan approved by**: Someone/' "$PLAN"
check "approval lines without the prompt -> stale/unrecorded" 'Blocked by the plan gate' "$(edit "$SRC")"
write_plan

# ================================================================ 3. the person approves
out=$(prompt 'approve plan')
check "approve plan -> approved"           'approved the implementation plan for PAY-1' "$out"
check "approval tells the person"          '"systemMessage"'             "$out"
check "approval is not a block"            '!"decision":"block"'         "$out"
grepf "plan stamped with the approver"     '^- \*\*Plan approved by\*\*: Dana Dev <dana@example.com>' "$PLAN"
grepf "plan stamped with a fingerprint"    '^- \*\*Plan fingerprint\*\*: [0-9a-f]{12}$' "$PLAN"
[ -f "$R/.git/aidlc-plans/PAY-1" ] && ok_ || no_ "approval recorded under .git"
grepf "approval audited"                   'plan-approved: PAY-1'        "$R/.git/aidlc-audit.log"
check "listed file -> allowed"             EMPTY                         "$(edit "$SRC")"
check "file under a listed folder -> allowed" EMPTY                      "$(edit "$R/src/orders/Line.cs")"
check "unlisted file -> deny"              'not in the approved plan'    "$(edit "$R/src/Other.cs")"
check "prompt reminder: approved"          'Plan approved by Dana Dev'   "$(prompt 'implement it')"
check "case and wording: Approve the plan" 'approved the implementation plan' "$(prompt 'Approve the plan, looks good')"
check "a sentence mentioning approval is not one" '!approved the implementation plan' "$(prompt 'can you explain how to approve plan files?')"

# ================================================================ 4. a changed plan withdraws the approval
sleep 1; sed -i.bak 's/^Revert the commit; no migration.$/Revert the commit; a migration adds an index./' "$PLAN"
check "changed plan -> stale"              'changed after it was approved' "$(edit "$SRC")"
check "stale reminder on the prompt"       'changed after'               "$(prompt 'continue to implement it')"
prompt 'approve plan' >/dev/null
check "re-approved -> allowed"             EMPTY                         "$(edit "$SRC")"
write_plan "src/Other.cs"
check "plan grows a file -> blocked until approved" 'Blocked by the plan gate' "$(edit "$R/src/Other.cs")"
prompt 'approve plan' >/dev/null
check "new file approved -> allowed"       EMPTY                         "$(edit "$R/src/Other.cs")"
rm -f "$R/.git/aidlc-plans/PAY-1" "$R/.git/aidlc-plans/PAY-1.ok"
check "no record on this clone -> unrecorded" 'no record of the person approving' "$(edit "$SRC")"
prompt 'approve plan' >/dev/null
check "approved again on this clone"       EMPTY                         "$(edit "$SRC")"

# ================================================================ 5. modes
rm -f "$PLAN"
mode warn;    check "warn -> ask"          '"permissionDecision":"ask"'  "$(edit "$SRC")"
mode observe; check "observe -> allow"     EMPTY                         "$(edit "$SRC")"
grepf "observe -> logged"                  'would-deny: Blocked by the plan gate' "$R/.git/aidlc-audit.log"
mode off;     check "off -> allow"         EMPTY                         "$(edit "$SRC")"
check "off -> no plan reminder"            '!plan gate'                  "$(prompt 'add it')"
sed -i.bak '/^plan_gate:/d' "$R/aidlc.yaml"
check "missing key = observe (allow)"      EMPTY                         "$(edit "$SRC")"
printf 'plan_gate: enforce\n' >> "$R/aidlc.yaml"
check "enforce again -> deny"              'no implementation plan'      "$(edit "$SRC")"
# shell writes go through the same gate
check "shell write to source -> deny"      'Blocked by the plan gate'    "$(fresh; hook claude pre-shell "{\"session_id\":\"s1\",\"cwd\":\"$R\",\"tool_input\":{\"command\":\"echo x > src/Refund.cs\"}}")"

# ================================================================ 6. which work needs a plan
G checkout -q -b chore/tidy-logs
check "improvement -> no plan needed"      EMPTY                         "$(edit "$SRC")"
G checkout -q -b fix/BUG-2-crash
mkdir -p "$R/docs/work/BUG-2"; printf '# BUG-2\n## 2. Observed behaviour\nThe refund page crashes with a null reference when the order has no lines.\n## 3. Expected\n' > "$R/docs/work/BUG-2/bug.md"
check "bug -> plan needed"                 'no implementation plan'      "$(edit "$SRC")"
mkdir -p "$R/tests"
check "bug: developer's test before the plan -> deny" 'no implementation plan' "$(edit "$R/tests/RefundTests.cs")"
git -C "$R" config aidlc.role qa
check "bug: QA's reproducing test before the plan -> allowed" EMPTY      "$(edit "$R/tests/RefundTests.cs")"
check "bug: QA still cannot write the fix"  'no implementation plan'     "$(edit "$SRC")"
git -C "$R" config --unset aidlc.role
G checkout -q -b feat/PAY-1-refund-2 feat/PAY-1-refund 2>/dev/null || G checkout -q feat/PAY-1-refund
printf 'build fix: pipeline red after the SDK bump\nexpires: 2999-01-01\n' > "$R/.aaid-story"
check "dated exemption -> no plan needed"  EMPTY                         "$(edit "$SRC")"
rm -f "$R/.aaid-story"

# QA test code on a story: allowed before the plan; the developer's is not
check "story: developer's unit test before the plan -> deny" 'Blocked by the plan gate' "$(edit "$R/tests/RefundTests.cs")"
git -C "$R" config aidlc.role qa
check "story: QA's test before the plan -> allowed" EMPTY              "$(edit "$R/tests/RefundTests.cs")"
git -C "$R" config --unset aidlc.role

# ================================================================ 7. roles: the developer approves
write_plan; printf 'role_mode: enforce\narchitects: lead@example.com\n' >> "$R/aidlc.yaml"
git -C "$R" config aidlc.role qa
check "QA cannot approve a code plan"      'approved by the developer'   "$(prompt 'approve plan')"
git -C "$R" config aidlc.role dev
check "developer approves"                 'approved the implementation plan' "$(prompt 'approve plan')"
sed -i.bak '/^role_mode:/d; /^architects:/d' "$R/aidlc.yaml"

# ================================================================ 8. other agents' dialects
rm -f "$PLAN" "$R/.git/aidlc-plans/PAY-1"*
check "cursor edit without a plan -> deny" '"permission":"deny"'         "$(fresh; hook cursor pre-edit "{\"conversation_id\":\"c1\",\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$SRC\"},\"workspace_roots\":[\"$R\"]}")"
write_plan
check "codex prompt approves"              'approved the implementation plan' "$(fresh; hook codex prompt "{\"session_id\":\"s2\",\"cwd\":\"$R\",\"prompt\":\"approve plan\"}")"
check "codex edit then allowed"            EMPTY                         "$(fresh; hook codex pre-edit "{\"session_id\":\"s2\",\"cwd\":\"$R\",\"tool_name\":\"apply_patch\",\"tool_input\":{\"command\":\"*** Begin Patch\\n*** Update File: src/Refund.cs\\n@@\\n-a\\n+b\\n*** End Patch\"}}")"

# ================================================================ 9. CI: work-item-check
C="$T/ci"; mkdir -p "$C/docs/work/PAY-9" "$C/src" "$C/.githooks"; git -C "$C" init -q; git -C "$C" symbolic-ref HEAD refs/heads/main
printf 'work_dir: docs/work\nid_regex: [A-Z]+-[0-9]+\nid_shape_types: no\nsource_extensions: ts\nwork_item_mode: enforce\nplan_gate: enforce\n' > "$C/aidlc.yaml"
CG() { git -C "$C" -c core.hooksPath=/dev/null -c user.name=t -c user.email=t@t "$@"; }
echo x > "$C/README.md"; CG add -A; CG commit -qm "chore: start"; CG checkout -qb feat/PAY-9-x
printf '# PAY-9\n## 3. Acceptance criteria\n- **AC-1**: **Given** a, **When** b, **Then** c.\n## 4. Edge cases\n## Implementation record\n- **Developer review**: read it all\n- **Reviewed by**: Dana 2026-12-20\n' > "$C/docs/work/PAY-9/story.md"
echo 'export const a = 1' > "$C/src/a.ts"; CG add -A; CG commit -qm "feat: PAY-9 a"
WIC() { ( cd "$C" && sh "$H/work-item-check.sh" --diff main --branch feat/PAY-9-x 2>&1 ); }
out=$(WIC); rc=$?
check "ci: code without a plan -> problem"  'no approved implementation plan' "$out"; [ $rc -eq 1 ] && ok_ || no_ "ci: fails the build" "rc=$rc"
R=$C; PLAN="$C/docs/work/PAY-9/plan.md"; write_plan; sed -i.bak 's/PAY-1/PAY-9/g' "$PLAN"
out=$(WIC); check "ci: unapproved plan -> problem" 'not approved' "$out"
( cd "$C" && AIDLC_WORK_DIR=docs/work; . "$H/plan-gate.sh"; plan_stamp "$PLAN" "Dana" x; fp=$(plan_fingerprint "$PLAN"); plan_stamp "$PLAN" "Dana" "$fp" )
out=$(WIC); rc=$?; check "ci: approved plan -> ok" 'OK' "$out"; [ $rc -eq 0 ] && ok_ || no_ "ci: approved plan passes" "rc=$rc :: $out"
echo "changed" >> "$PLAN"
out=$(WIC); check "ci: plan changed after approval -> problem" 'changed after it was approved' "$out"
sed -i.bak 's/^plan_gate: enforce/plan_gate: observe/' "$C/aidlc.yaml"
out=$(WIC); rc=$?; check "ci: observe -> note only" 'plan_gate' "$out"; [ $rc -eq 0 ] && ok_ || no_ "ci: observe does not fail" "rc=$rc"

# ================================================================ 10. init and sync
N="$T/new"; mkdir -p "$N"; git -C "$N" init -q; git -C "$N" symbolic-ref HEAD refs/heads/main
( cd "$N" && sh "$A" init . --yes >/dev/null 2>&1 )
grepf "init: new project enforces the plan gate" '^plan_gate: enforce' "$N/aidlc.yaml"
[ -f "$N/.aidlc/hooks/plan-gate.sh" ] && ok_ || no_ "init: vendors plan-gate.sh"
[ -f "$N/.aidlc/workflows/plan-change.md" ] && ok_ || no_ "init: installs the plan-change workflow"
grepf "init: plan template" 'Plan approved by' "$(ls "$N"/docs/templates/plan-template.md "$N"/*/templates/plan-template.md 2>/dev/null | head -1)"
grepf "init: agent context names the plan rule" 'approve plan' "$(ls "$N/AGENTS.md" "$N/CLAUDE.md" 2>/dev/null | head -1)"
D=$(cd "$N" && sh "$A" doctor . 2>&1); check "doctor reports the plan gate" 'plan_gate: enforce' "$D"

rm -rf "$T"
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
