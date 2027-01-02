#!/bin/sh
# run-prompt-scope.sh — each gate runs only for its own case. A prompt that asks for a code change
# gets the story, criteria, plan and role guidance; a greeting, a question, a document or a board
# request gets none of it and starts no guardrail. Whatever the prompt said, the gates still run on
# the edit itself, in order, and the first that fails answers.
# usage: run-prompt-scope.sh <framework-root>
set -u
# Never touch this PC's real PATH, shell startup files or user variables from a test.
export AIDLC_NO_PATH=1 AIDLC_PATH_WINDOWS=no
FW=$(cd "$1" && pwd)
T=$(mktemp -d 2>/dev/null || echo "${TMPDIR:-/tmp}/aidlc-scope-$$"); mkdir -p "$T"
pass=0; fail=0
check() {  # check <name> <substring | !substring | EMPTY> <output>
  case "$2" in
    EMPTY) ok=no; [ -z "$3" ] && ok=yes ;;
    !*) ok=yes; case "$3" in *"${2#!}"*) ok=no ;; esac ;;
    *) ok=no; case "$3" in *"$2"*) ok=yes ;; esac ;;
  esac
  if [ "$ok" = yes ]; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL [$1] want '$2' got: $(printf '%s' "$3" | tr '\n' '|' | cut -c1-300)"; fi
}
R="$T/repo"; mkdir -p "$R/src" "$R/docs/work/123" "$R/.aidlc/workflows"
git -C "$R" init -q; git -C "$R" symbolic-ref HEAD refs/heads/feature/123-refund
cat > "$R/aidlc.yaml" <<'EOF'
work_dir: docs/work
id_regex: [0-9]{3,}
id_shape_types: no
source_extensions: cs ts
feature_source_pattern:
plan_gate: enforce
ready_gate: on
role_mode: enforce
EOF
cp "$FW"/processes/dev/commands/implement.md "$FW"/processes/ba/commands/write-story.md "$FW"/processes/arch/commands/write-adr.md "$R/.aidlc/workflows/"
STORY="$R/docs/work/123/story.md"
printf '# 123\n| **Readiness** | `ready` |\n## 3. Acceptance criteria\n- **AC-1**: **Given** a paid order, **When** refunded, **Then** the balance is restored.\n## 4. Edge cases\n' > "$STORY"
hook() { rm -rf "$R/.git/aidlc-dedupe" "$R/.git/aidlc-cache"; printf '%s' "$2" | CLAUDE_PROJECT_DIR="$R" sh "$FW/engine/aidlc-hook.sh" claude "$1" 2>&1; }
prompt() { hook prompt "{\"session_id\":\"s\",\"cwd\":\"$R\",\"prompt\":\"$1\"}"; }
edit() { hook pre-edit "{\"session_id\":\"s\",\"cwd\":\"$R\",\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"$R/$1\",\"old_string\":\"a\",\"new_string\":\"b\"}}"; }

# each <label> <want> : every prompt on stdin, up to 8 at once (each its own session, so no shared cache)
each() {
  _n=0; : > "$T/list"
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    _n=$((_n + 1)); printf '%s\n' "$p" >> "$T/list"
    printf '%s' "{\"session_id\":\"$1-$_n\",\"cwd\":\"$R\",\"prompt\":\"$p\"}" | CLAUDE_PROJECT_DIR="$R" sh "$FW/engine/aidlc-hook.sh" claude prompt > "$T/out-$_n" 2>&1 &
    [ $((_n % 8)) -eq 0 ] && wait
  done
  wait; _n=0
  while IFS= read -r p; do _n=$((_n + 1)); check "$1: $p" "$2" "$(cat "$T/out-$_n")"; done < "$T/list"
}

# ================================================================ nothing to do with code: silent
each silent EMPTY <<'EOF'
hi
thanks, looks good
what does this code do?
can you explain how to add an endpoint
describe this code
describe this project workflow
Write a story for the refund endpoint
please create a user story to implement login
update the acceptance criteria of 123
create a test plan for 123
draft the PRD
create the pull request
run the build and the tests
raise a bug: the total is wrong
write a bug report for the refund page
EOF

# ================================================================ a code change: story, plan and role
each code '[plan gate]' <<'EOF'
write the code from story 123 based on its acceptance criteria
implement story 123
hi, please add a refund endpoint
Can you fix the login bug?
refactor the order service
update the story and implement it
write a function that sums the lines
/implement 123
EOF
out=$(prompt 'implement story 123')
check "code: the story's criteria are counted" 'OK, 1 acceptance criteria' "$out"
check "code: the role is stated"               'Your role on this PC'      "$out"

# ================================================================ workflows: the role check, not the code gates
out=$(prompt '/write-story 124')
check "write-story: no issue gate"  '![issue gate]' "$out"
check "write-story: no plan gate"   '![plan gate]'  "$out"
check "write-adr: role check runs"  '"decision":"block"' "$(prompt '/write-adr cache')"

# ================================================================ the other prompt checks keep their case
check "delete the repo: refused"    '"decision":"block"' "$(prompt 'delete the whole repository')"
check "approve plan: answered"      'no plan for 123'    "$(prompt 'approve plan')"

# ================================================================ the edit gates do not depend on the prompt
prompt 'hi' >/dev/null
check "edit a story: allowed" EMPTY "$(edit docs/work/123/story.md)"
check "code without a plan: denied" 'no implementation plan yet' "$(edit src/A.cs)"
printf '# 123\n| **Readiness** | `draft` |\n## 3. Acceptance criteria\n- **AC-1**: **Given** a, **When** b, **Then** c.\n## 4. Edge cases\n' > "$STORY"
out=$(edit src/A.cs)
check "first failure answers: ready gate" 'ready gate' "$out"; check "... and not the plan gate" '!plan gate' "$out"
printf '# 123\n| **Readiness** | `draft` |\n## 3. Acceptance criteria\n- **AC-1**: **Given** <state>, **When** <action>, **Then** <observable outcome>.\n## 4. Edge cases\n' > "$STORY"
out=$(edit src/A.cs)
check "first failure answers: criteria"   'no acceptance criteria' "$out"; check "... and not the ready gate" '!ready gate' "$out"
rm -f "$STORY"
check "first failure answers: no story"   'no description for 123' "$(edit src/A.cs)"
git -C "$R" symbolic-ref HEAD refs/heads/main
check "first failure answers: no id"      'names no work item'     "$(edit src/A.cs)"

# ================================================================ security: once, at the end of the turn
SECRET='const k = "AKIAIOSFODNN7EXAMPLE";'
post() { hook post-edit "{\"session_id\":\"$1\",\"cwd\":\"$R\",\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"$2\"}}"; }
stop() { hook stop "{\"session_id\":\"$1\",\"cwd\":\"$R\"}"; }
printf '%s\n' "$SECRET" > "$R/src/k.ts"
echo 'guard_quality: off' >> "$R/aidlc.yaml"
check "query: stop is silent" EMPTY "$(stop q)"
check "after an edit: only recorded"     EMPTY "$(post e1 "$R/src/k.ts")"
out=$(stop e1)
check "end of turn: secret blocks"       '"decision":"block"' "$out"
check "end of turn: names the finding"   'AWS access key'     "$out"
check "end of turn: secret not printed"  '!AKIAIOSFODNN7'     "$out"
check "end of turn: rotate it"           'ROTATED'            "$out"
echo 'const k = 1;' > "$R/src/k.ts"; post e1 "$R/src/k.ts" >/dev/null
check "fixed: the turn ends"             EMPTY "$(stop e1)"
echo 'guard_security_edit: off' >> "$R/aidlc.yaml"
printf '%s\n' "$SECRET" > "$R/src/k.ts"; post e2 "$R/src/k.ts" >/dev/null
check "both guards off: no scan"         EMPTY "$(stop e2)"
AIDLC_LOCKED_GUARDS=guard_security_edit; export AIDLC_LOCKED_GUARDS
post e3 "$R/src/k.ts" >/dev/null
check "locked by the platform: scanned"  'AWS access key' "$(stop e3)"
# a worktree (.git is a file) and a folder that is no repository
git -C "$R" -c user.name=t -c user.email=t@example.com commit -q --allow-empty -m "chore: start"
M=$R; git -C "$M" worktree add -q "$T/wt" -b chore/wt 2>/dev/null; R="$T/wt"; cp "$M/aidlc.yaml" "$R/"; mkdir -p "$R/src"
printf '%s\n' "$SECRET" > "$R/src/k.ts"; post w1 "$R/src/k.ts" >/dev/null
check "worktree: scanned at the end"     'AWS access key' "$(stop w1)"
R="$T/plain"; mkdir -p "$R/src"; cp "$M/aidlc.yaml" "$R/"; printf '%s\n' "$SECRET" > "$R/src/k.ts"
check "no git repository: scanned at the edit" 'AWS access key' "$(post p1 "$R/src/k.ts")"

rm -rf "$T"
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
