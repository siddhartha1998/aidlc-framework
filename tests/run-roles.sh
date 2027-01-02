#!/bin/sh
# run-roles.sh — per-person roles (aidlc.yaml role_mode, git config aidlc.role, architects list):
#   agent edits, shell writes and workflow prompts by role; the pre-commit role check;
#   aidlc role / aidlc join --role; init making the setup person the architect.
# usage: run-roles.sh <framework-root>
set -u
# Never touch this PC's real PATH, shell startup files or user variables from a test.
export AIDLC_NO_PATH=1 AIDLC_PATH_WINDOWS=no
FW=$(cd "$1" && pwd); A="$FW/bin/aidlc"; H="$FW/engine"
T=$(mktemp -d 2>/dev/null || echo "${TMPDIR:-/tmp}/aidlc-roles-$$"); mkdir -p "$T"
pass=0; fail=0
check() {  # check <name> <pattern | !pattern> <output>
  case "$2" in
    !*) if printf '%s' "$3" | grep -q -E -- "${2#!}"; then fail=$((fail+1)); echo "FAIL [$1] should not match /${2#!}/ :: $(printf '%s' "$3" | tr '\n' '|' | cut -c1-300)"; else pass=$((pass+1)); fi ;;
    *)  if printf '%s' "$3" | grep -q -E -- "$2"; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL [$1] want /$2/ :: $(printf '%s' "$3" | tr '\n' '|' | cut -c1-300)"; fi ;;
  esac
}
rc_is() { if [ "$2" -eq "$3" ]; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL [$1] rc=$2, want $3 :: $(printf '%s' "${4:-}" | tr '\n' '|' | cut -c1-300)"; fi; }
fresh() { rm -rf "$R/.git/aidlc-dedupe" "$R/.git/aidlc-cache"; }
edit() {  # edit <file> : claude pre-edit decision for writing <file>
  fresh; printf '%s' "{\"session_id\":\"s\",\"cwd\":\"$R\",\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"$R/$1\",\"old_string\":\"a\",\"new_string\":\"b\"}}" \
    | CLAUDE_PROJECT_DIR="$R" sh "$H/aidlc-hook.sh" claude pre-edit 2>&1
}
shell() { fresh; printf '%s' "{\"session_id\":\"s\",\"cwd\":\"$R\",\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"$1\"}}" | CLAUDE_PROJECT_DIR="$R" sh "$H/aidlc-hook.sh" claude pre-shell 2>&1; }
prompt() { fresh; printf '%s' "{\"session_id\":\"s\",\"cwd\":\"$R\",\"prompt\":\"$2\"}" | CLAUDE_PROJECT_DIR="$R" sh "$H/aidlc-hook.sh" "$1" prompt 2>&1; }
as() { git -C "$R" config aidlc.role "$1"; }
email() { git -C "$R" config user.email "$1"; }
mode() { sed -i.bak "s/^role_mode: .*/role_mode: $1/" "$R/aidlc.yaml"; rm -f "$R/aidlc.yaml.bak"; }
DENY='"permissionDecision":"deny"'; ASK='"permissionDecision":"ask"'

# ================================================================ fixture
R="$T/repo"; mkdir -p "$R/src" "$R/tests" "$R/docs/work/123" "$R/docs/adr" "$R/.aidlc/workflows"
git -C "$R" init -q; git -C "$R" symbolic-ref HEAD refs/heads/feat/123-refund
cat > "$R/aidlc.yaml" <<'EOF'
work_dir: docs/work
id_regex: [0-9]{3,}
source_extensions: cs ts py json
trace_test_globs: tests/* *Tests.cs *.spec.ts
adr_dir: docs/adr
planning_dir: docs/planning
guard_story: off
guard_prompt_context: off
role_mode: enforce
architects: Lead@Example.com
EOF
for w in implement:dev write-adr:arch write-story:ba test-plan:qa aidlc:all; do
  printf -- '---\ndescription: x\nrole: %s\n---\nbody\n' "${w#*:}" > "$R/.aidlc/workflows/${w%%:*}.md"
done
printf -- '---\ndescription: x\nrole: dev\nnext: review-code test-plan write-adr\n---\nbody\n' > "$R/.aidlc/workflows/implement.md"
printf -- '---\ndescription: x\nrole: qa\nnext: implement\n---\nbody\n' > "$R/.aidlc/workflows/test-plan.md"
printf -- '---\ndescription: x\nrole: dev\n---\nbody\n' > "$R/.aidlc/workflows/review-code.md"
email dev@example.com

# ================================================================ agent edits by role
as qa
check "qa: product code refused"        "$DENY" "$(edit src/Refund.cs)"
check "qa: refusal names the role"      "role on this PC is qa" "$(edit src/Refund.cs)"
check "qa: test code allowed"           "!$DENY" "$(edit tests/RefundTests.cs)"
check "qa: test by name pattern"        "!$DENY" "$(edit src/RefundTests.cs)"
check "qa: test plan allowed"           "!$DENY" "$(edit docs/work/123/test-plan.md)"
check "qa: ADR refused"                 "$DENY" "$(edit docs/adr/0001-db.md)"
check "qa: package.json is code"        "$DENY" "$(edit package.json)"
as ba
check "ba: test code refused"           "$DENY" "$(edit tests/RefundTests.cs)"
check "ba: story allowed"               "!$DENY" "$(edit docs/work/123/story.md)"
check "ba: Dockerfile refused"          "$DENY" "$(edit Dockerfile)"
check "ba: says documents only"         "documents" "$(edit src/Refund.cs)"
as pm
check "pm: code refused"                "$DENY" "$(edit src/Refund.cs)"
check "pm: report allowed"              "!$DENY" "$(edit docs/status.md)"
as ops
check "ops: product code refused"       "$DENY" "$(edit src/Refund.cs)"
check "ops: says what ops changes"      "Ops changes CI/CD and deployment files" "$(edit src/Refund.cs)"
check "ops: test code refused"          "$DENY" "$(edit tests/RefundTests.cs)"
check "ops: plain script is code"       "$DENY" "$(edit build.sh)"
check "ops: Dockerfile allowed"         "!$DENY" "$(edit Dockerfile)"
check "ops: compose allowed"            "!$DENY" "$(edit docker-compose.prod.yml)"
check "ops: terraform allowed"          "!$DENY" "$(edit infra/main.tf)"
check "ops: k8s manifest allowed"       "!$DENY" "$(edit k8s/api.yaml)"
check "ops: helm chart allowed"         "!$DENY" "$(edit charts/api/values.yaml)"
check "ops: deploy script allowed"      "!$DENY" "$(edit deploy/release.sh)"
check "ops: bicep allowed"              "!$DENY" "$(edit main.bicep)"
check "ops: runbook allowed"            "!$DENY" "$(edit docs/releases/r1.md)"
check "ops: ADR refused"                "$DENY" "$(edit docs/adr/0001-db.md)"
check "ops: pipeline file stays agent-protected" "guardrail file" "$(edit azure-pipelines.yml)"
check "qa: deployment file refused"     "CI/CD or deployment file" "$(as qa; edit infra/main.tf)"
as dev
check "dev: Dockerfile allowed"         "!$DENY" "$(edit Dockerfile)"
as dev
check "dev: code allowed"               "!$DENY" "$(edit src/Refund.cs)"
check "dev: tests allowed"              "!$DENY" "$(edit tests/RefundTests.cs)"
check "dev: ADR refused"                "$DENY" "$(edit docs/adr/0001-db.md)"
check "dev: story design refused"       "$DENY" "$(edit docs/work/123/design.md)"
check "dev: system design refused"      "$DENY" "$(edit docs/planning/design-billing.md)"
check "dev: threat model refused"       "$DENY" "$(edit docs/work/123/threat-model.md)"
check "dev: story allowed"              "!$DENY" "$(edit docs/work/123/story.md)"
as architect
check "architect not listed -> dev"     "$DENY" "$(edit docs/adr/0001-db.md)"
check "architect not listed: says why"  "not in aidlc.yaml architects" "$(edit docs/adr/0001-db.md)"
email lead@example.com
check "architect listed (any case): ADR" "!$DENY" "$(edit docs/adr/0001-db.md)"
check "architect: code"                 "!$DENY" "$(edit src/Refund.cs)"
git -C "$R" config --unset aidlc.role
check "no role -> developer: code"      "!$DENY" "$(edit src/Refund.cs)"
check "no role -> developer: no ADR"    "$DENY" "$(edit docs/adr/0001-db.md)"
check "no role: tells to run join"      "aidlc join" "$(edit docs/adr/0001-db.md)"

# ---- modes
as qa
mode warn;    check "warn: asks instead"      "$ASK"  "$(edit src/Refund.cs)"
mode off;     check "off: nothing checked"    "!$DENY|$ASK" "$(edit src/Refund.cs)"
mode enforce

# ================================================================ shell writes
check "qa shell: redirect into code refused"   "$DENY" "$(shell 'echo x > src/Refund.cs')"
check "qa shell: redirect into tests allowed"  "!$DENY" "$(shell 'echo x > tests/a.py')"
check "qa shell: running a script is fine"     "!$DENY" "$(shell 'python tests/run.py')"
check "qa shell: cp into code refused"         "$DENY" "$(shell 'cp /tmp/x.cs src/Refund.cs')"
as dev
check "dev shell: write ADR refused"           "$DENY" "$(shell 'echo x > docs/adr/0002.md')"

# ================================================================ workflows by role
as qa
check "qa runs implement: blocked"        '"decision":"block"' "$(prompt claude '/implement 123')"
check "qa: block says whose workflow"     "workflow for the dev role" "$(prompt claude '/implement 123')"
check "qa runs test-plan: fine"           '!"decision":"block"' "$(prompt claude '/test-plan 123')"
check "qa runs the router: fine"          '!"decision":"block"' "$(prompt claude '/aidlc')"
check "qa: role reminder on a code request" "Your role on this PC: QA" "$(prompt claude 'add the refund endpoint')"
check "qa: no role reminder on a greeting" "!Your role on this PC" "$(prompt claude 'hello')"
as dev
check "dev runs write-adr: blocked"       '"decision":"block"' "$(prompt claude '/write-adr cache')"
check "dev runs write-story: fine"        '!"decision":"block"' "$(prompt claude '/write-story 123')"
check "dev, codex wording: blocked"       'write-adr is a workflow for the architect' "$(prompt codex 'please run the write-adr workflow for caching')"
check "dev, gemini command: blocked"      'write-adr is a workflow' "$(prompt gemini '/aidlc:write-adr cache')"
as architect
check "architect runs write-adr: fine"    '!write-adr is a workflow' "$(prompt claude '/write-adr cache')"
as ba
mode warn
check "warn: ba runs implement -> told"   'workflow for the dev role' "$(prompt claude '/implement 123')"
check "warn: not blocked"                 '!"decision":"block"' "$(prompt claude '/implement 123')"
mode enforce

# ================================================================ next steps after a workflow
as dev
o=$(prompt claude '/implement 123')
check "next: list after the workflow"     'Next steps:' "$o"
check "next: own role's step offered"     '/review-code - ' "$o"
check "next: dev may run a qa workflow"   '/test-plan - ' "$o"
check "next: architect's step handed over" 'Hand over to: /write-adr \(architect\)' "$o"
check "next: not offered as a step"       '!/write-adr - ' "$o"
check "next: replaces the single line"    'replaces the Next: line' "$o"
check "next: gemini spelling"             '/aidlc:review-code - ' "$(prompt gemini '/aidlc:implement 123')"
check "next: codex spelling"              'run the review-code workflow - ' "$(prompt codex 'please run the implement workflow for 123')"
check "next: none for a plain prompt"     '!\[aidlc next\]' "$(prompt claude 'what does this code do')"
check "next: none without a next: line"   '!\[aidlc next\]' "$(prompt claude '/write-story 123')"
as qa
o=$(prompt claude '/test-plan 123')
check "next: qa hands implement to dev"   'Hand over to: /implement \(dev\)' "$o"
check "next: qa has nothing of its own"   'nothing for your role' "$o"
as architect
check "next: architect offered everything" '/write-adr - ' "$(prompt claude '/implement 123')"
as qa
mode off
check "next: roles off -> all offered"    '/implement - ' "$(prompt claude '/test-plan 123')"
mode enforce

# ================================================================ pre-commit role check
G() { git -C "$R" -c core.hooksPath=/dev/null -c user.name=t "$@"; }
RC() { out=$(cd "$R" && sh "$H/role-check.sh" --staged 2>&1); rc=$?; }
echo base > "$R/README.md"; G add README.md; G commit -qm base
as qa
echo a > "$R/src/Refund.cs"; G add src/Refund.cs
RC; rc_is "commit: qa product code refused" $rc 1 "$out"; check "commit: lists the file" "src/Refund.cs" "$out"
G reset -q
echo t > "$R/tests/RefundTests.cs"; G add tests/RefundTests.cs
RC; rc_is "commit: qa test code fine" $rc 0 "$out"
G add src/Refund.cs; mode warn
RC; rc_is "commit: warn mode passes" $rc 0 "$out"; check "commit: warn mode warns" "WARNING" "$out"
mode enforce
: > "$R/.git/MERGE_HEAD"; RC; rc_is "commit: merge skipped" $rc 0 "$out"; rm -f "$R/.git/MERGE_HEAD"
as dev; RC; rc_is "commit: dev product code fine" $rc 0 "$out"
G reset -q
echo p > "$R/azure-pipelines.yml"; G add azure-pipelines.yml
as ops; RC; rc_is "commit: ops pipeline by hand fine" $rc 0 "$out"
as qa;  RC; rc_is "commit: qa pipeline refused" $rc 1 "$out"
G reset -q

# ================================================================ aidlc role / aidlc join --role
email dev@example.com
out=$(sh "$A" role qa "$R" 2>&1); rc_is "aidlc role qa" $? 0 "$out"
[ "$(git -C "$R" config aidlc.role)" = qa ] && pass=$((pass+1)) || { fail=$((fail+1)); echo "FAIL [aidlc role sets git config]"; }
out=$(sh "$A" role architect "$R" 2>&1); rc_is "aidlc role architect, not listed: refused" $? 1 "$out"
check "aidlc role architect: says who adds you" "an architect adds you" "$out"
[ "$(git -C "$R" config aidlc.role)" = qa ] && pass=$((pass+1)) || { fail=$((fail+1)); echo "FAIL [refused role leaves the old one]"; }
email lead@example.com
out=$(sh "$A" role architect "$R" 2>&1); rc_is "aidlc role architect, listed" $? 0 "$out"
check "aidlc role: shows it" "your role: architect" "$(sh "$A" role "$R" 2>&1)"
out=$(sh "$A" role wizard "$R" 2>&1); rc_is "aidlc role: unknown role" $? 2 "$out"
out=$(sh "$A" join "$R" --role ba --no-test </dev/null 2>&1)
check "join --role ba" "your role in .*: ba" "$out"
[ "$(git -C "$R" config aidlc.role)" = ba ] && pass=$((pass+1)) || { fail=$((fail+1)); echo "FAIL [join --role sets it]"; }

# ================================================================ init: the setup person is the architect
I="$T/init"; mkdir -p "$I"; git -C "$I" init -q; git -C "$I" config user.email Setup@Example.com
echo '{"name":"x"}' > "$I/package.json"
sh "$A" init "$I" --yes --agents claude --ci none --mode new --no-test >/dev/null 2>&1
check "init: role_mode enforce (new)" "^role_mode: enforce" "$(cat "$I/aidlc.yaml")"
check "init: setup person is architect" "^architects: setup@example.com" "$(cat "$I/aidlc.yaml")"
[ "$(git -C "$I" config aidlc.role)" = architect ] && pass=$((pass+1)) || { fail=$((fail+1)); echo "FAIL [init: aidlc.role architect]"; }
check "init: pre-commit runs the role check" "role-check" "$(cat "$I/.githooks/pre-commit")"
[ -f "$I/.aidlc/hooks/role-check.sh" ] && pass=$((pass+1)) || { fail=$((fail+1)); echo "FAIL [init: role-check vendored]"; }
check "doctor: roles section" "your role on this PC: architect" "$(sh "$A" doctor "$I" 2>&1)"
E="$T/existing"; mkdir -p "$E"; git -C "$E" init -q; git -C "$E" config user.email a@b.c
echo '{"name":"x"}' > "$E/package.json"; git -C "$E" add -A; git -C "$E" -c core.hooksPath=/dev/null -c user.name=t commit -qm x
sh "$A" init "$E" --yes --agents claude --ci none --no-test >/dev/null 2>&1
check "init: role_mode warn (existing)" "^role_mode: warn" "$(cat "$E/aidlc.yaml")"

rm -rf "$T"
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
