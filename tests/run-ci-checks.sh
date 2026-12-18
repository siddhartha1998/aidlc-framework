#!/bin/sh
# run-ci-checks.sh — the pull-request checks nobody can skip, and what makes them meaningful:
#   work-item-check.sh (branch -> work item with criteria, commit messages, developer sign-off),
#   role-check.sh --ci (architecture decisions by architects, list read from the target branch),
#   the agent may not write the developer's sign-off (dispatcher), init: CODEOWNERS + CI steps.
# usage: run-ci-checks.sh <framework-root>
set -u
# Never touch this PC's real PATH, shell startup files or user variables from a test.
export AIDLC_NO_PATH=1 AIDLC_PATH_WINDOWS=no
FW=$(cd "$1" && pwd); A="$FW/bin/aidlc"; H="$FW/engine"
T=$(mktemp -d 2>/dev/null || echo "${TMPDIR:-/tmp}/aidlc-ci-$$"); mkdir -p "$T"
pass=0; fail=0
expect() {  # expect <name> <want-rc> <grep-pattern-or-empty> <cmd...>
  name=$1; want=$2; pat=$3; shift 3
  out=$("$@" 2>&1); rc=$?
  if [ "$rc" -eq "$want" ] && { [ -z "$pat" ] || printf '%s' "$out" | grep -q -E -- "$pat"; }; then pass=$((pass+1))
  else fail=$((fail+1)); echo "FAIL [$name] want rc=$want /$pat/ got rc=$rc :: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"; fi
}
ok_()  { pass=$((pass+1)); }
no_()  { fail=$((fail+1)); echo "FAIL [$1] ${2:-}"; }
grepf(){ if grep -q -E -- "$2" "$3" 2>/dev/null; then ok_; else no_ "$1" "/$2/ not in ${3#$T/}"; fi; }
G() { git -C "$R" -c core.hooksPath=/dev/null -c user.name=t "$@"; }
in_r() { ( cd "$R" && "$@" ); }

# ================================================================ fixture
R="$T/repo"; mkdir -p "$R/.githooks" "$R/docs/work" "$R/src"; git -C "$R" init -q; git -C "$R" symbolic-ref HEAD refs/heads/main
cat > "$R/aidlc.yaml" <<'EOF'
work_dir: docs/work
id_regex: [A-Za-z]+-[0-9]+(-[0-9]+)*
id_shape_types: no
source_extensions: ts
work_item_mode: enforce
role_mode: enforce
architects: Lead@Example.com
EOF
cp "$FW/standards/git/commit-msg" "$R/.githooks/commit-msg"
echo x > "$R/README.md"; G -c user.email=lead@example.com add -A; G -c user.email=lead@example.com commit -qm "chore: start"

story() {  # story <ID> <ac: yes|no> <review: yes|no>
  mkdir -p "$R/docs/work/$1"
  { printf '# %s\n\n## 3. Acceptance criteria\n\n' "$1"
    if [ "$2" = yes ]; then printf -- '- **AC-1**: **Given** a refund **When** asked **Then** it is paid\n'; else printf -- '- **AC-1**: **Given** <context> **When** <action> **Then** <outcome>\n'; fi
    printf '\n## 4. Edge cases\n\n## Implementation record\n\n'
    if [ "$3" = yes ]; then printf -- '- **Developer review**: read the whole diff, removed a dead branch\n- **Reviewed by**: Dev  2026-12-17\n'
    else printf -- '- **Developer review**: <what YOU checked in the diff, what you deleted, what you changed your\n  mind about.>\n- **Reviewed by**: <your name>  <date>\n'; fi
  } > "$R/docs/work/$1/story.md"
}
branch() {  # branch <name> : a fresh branch off main
  G checkout -q main; G branch -q -D "$1" 2>/dev/null; G checkout -q -b "$1"
  mkdir -p "$R/src" "$R/docs/adr" "$R/docs/work"
}
commit() {  # commit <message> [email] : commit everything
  G -c user.email="${2:-dev@example.com}" add -A; G -c user.email="${2:-dev@example.com}" commit -qm "$1"
}
WIC() { in_r sh "$H/work-item-check.sh" --diff main --branch "$1"; }

# ================================================================ 1. work-item check
branch feat/PAY-12-refund; story PAY-12 yes yes; echo 'export const r = 1' > "$R/src/refund.ts"; commit "feat(pay): PAY-12 refund a payment"
expect "wi: story, criteria, commits, sign-off -> pass"     0 "OK"                         WIC feat/PAY-12-refund

branch my-change; echo 'export const a = 1' > "$R/src/a.ts"; commit "feat: PAY-12 a"
expect "wi: branch without a work item -> fail"             1 "names no work item"         WIC my-change

branch feat/PAY-13-x; echo 'export const b = 1' > "$R/src/b.ts"; commit "feat: PAY-13 b"
expect "wi: no story file -> fail"                          1 "no description for PAY-13"  WIC feat/PAY-13-x

branch feat/PAY-14-x; story PAY-14 no yes; echo 'export const c = 1' > "$R/src/c.ts"; commit "feat: PAY-14 c"
expect "wi: template criteria -> fail"                      1 "no written acceptance criteria" WIC feat/PAY-14-x

branch feat/PAY-15-x; story PAY-15 yes no; echo 'export const d = 1' > "$R/src/d.ts"; commit "feat: PAY-15 d"
expect "wi: code without the developer review -> fail"      1 "Developer review.*is empty" WIC feat/PAY-15-x
expect "wi: ... and without Reviewed by"                    1 "Reviewed by.*is empty"      WIC feat/PAY-15-x

branch feat/PAY-16-docs; story PAY-16 yes no; echo "notes" > "$R/docs/notes.md"; commit "docs: PAY-16 notes"
expect "wi: no code changed -> no sign-off needed"          0 "review is not required"     WIC feat/PAY-16-docs

branch feat/PAY-17-x; story PAY-17 yes yes; echo 'export const e = 1' > "$R/src/e.ts"; commit "update stuff"
expect "wi: a commit without the standard -> fail"          1 "does not follow the commit standard" WIC feat/PAY-17-x

branch chore/tidy; echo 'export const f = 1' > "$R/src/f.ts"; commit "chore: tidy"
expect "wi: improvement branch needs no work item"          0 "no description required"    WIC chore/tidy

expect "wi: release branch not checked"                     0 "not checked"                WIC release/1.2
expect "wi: dependency bot not checked"                     0 "not checked"                WIC dependabot/npm/x-1.2

mkdir -p "$R/docs/work/BUG-7"
branch fix/BUG-7-crash
printf '# BUG-7\n\n## 7. The fix\n\n- **Developer review**: reproduced it, read the fix\n- **Reviewed by**: Dev  2026-12-17\n' > "$R/docs/work/BUG-7/bug.md"
echo 'export const g = 1' > "$R/src/g.ts"; commit "fix: BUG-7 stop the crash"
expect "wi: bug with its description and sign-off -> pass"  0 "OK"                         WIC fix/BUG-7-crash
printf '# BUG-7\n\n- **Developer review**: <what YOU checked>\n- **Reviewed by**: <your name>\n' > "$R/docs/work/BUG-7/bug.md"; commit "fix: BUG-7 reset"
expect "wi: bug without the sign-off -> fail"               1 "Developer review"           WIC fix/BUG-7-crash

branch epic/E-03-billing; echo 'export const h = 1' > "$R/src/h.ts"; commit "feat: E-03 h"
expect "wi: code on an epic branch -> fail"                 1 "epic is broken into stories" WIC epic/E-03-billing

sed -i.bak 's/^work_item_mode: .*/work_item_mode: warn/' "$R/aidlc.yaml"; rm -f "$R/aidlc.yaml.bak"
expect "wi: warn -> reported, build passes"                 0 "not failing the build"      WIC epic/E-03-billing
sed -i.bak 's/^work_item_mode: .*/work_item_mode: off/' "$R/aidlc.yaml"; rm -f "$R/aidlc.yaml.bak"
expect "wi: off -> nothing checked"                         0 "work_item_mode"             WIC epic/E-03-billing
G checkout -q -- aidlc.yaml 2>/dev/null; G checkout -q main; sed -i.bak 's/^work_item_mode: .*/work_item_mode: enforce/' "$R/aidlc.yaml"; rm -f "$R/aidlc.yaml.bak"
G -c user.email=lead@example.com commit -qam "chore: mode" 2>/dev/null

# stories in a separate planning repo, not checked out in CI
sed -i.bak 's#^work_dir: .*#work_dir: docs/work\nplanning_root: ../planning#' "$R/aidlc.yaml"; rm -f "$R/aidlc.yaml.bak"
branch feat/PAY-18-x; echo 'export const i = 1' > "$R/src/i.ts"; commit "feat: PAY-18 i"
expect "wi: planning repo absent -> branch and commits only" 0 "planning repository"        WIC feat/PAY-18-x
G checkout -q main; G checkout -q -- aidlc.yaml

# ================================================================ 2. role check in CI
RC() { in_r sh "$H/role-check.sh" --ci main; }
mkdir -p "$R/docs/adr"
branch feat/PAY-20-adr; echo "# ADR 1" > "$R/docs/adr/0001-db.md"; commit "docs: PAY-20 adr" dev@example.com
expect "role: ADR by a non-architect -> fail"               1 "0001-db.md"                 RC
branch feat/PAY-21-adr; echo "# ADR 2" > "$R/docs/adr/0002-q.md"; commit "docs: PAY-21 adr" LEAD@example.com
expect "role: ADR by an architect (any case) -> pass"       0 "no architecture decision"   RC
branch feat/PAY-22-code; echo 'export const j = 1' > "$R/src/j.ts"; commit "feat: PAY-22 j" dev@example.com
expect "role: code by a developer -> pass"                  0 "no architecture decision"   RC
branch feat/PAY-23-self; sed -i.bak 's/^architects: .*/architects: Lead@Example.com dev@example.com/' "$R/aidlc.yaml"; rm -f "$R/aidlc.yaml.bak"
echo "# ADR 3" > "$R/docs/adr/0003.md"; commit "docs: PAY-23 make me architect" dev@example.com
expect "role: a PR cannot add its own author as architect"  1 "aidlc.yaml"                 RC
G checkout -q main
branch feat/PAY-24-adr; sed -i.bak 's/^role_mode: .*/role_mode: warn/' "$R/aidlc.yaml"; rm -f "$R/aidlc.yaml.bak"
G -c user.email=lead@example.com commit -qam "chore: warn"; echo "# ADR 4" > "$R/docs/adr/0004.md"; commit "docs: PAY-24 adr" dev@example.com
expect "role: warn -> reported, build passes"               0 "not failing the build"      RC
G checkout -q main

# ================================================================ 3. the agent may not sign off for the developer
F="$R/docs/work/PAY-12/story.md"; branch feat/PAY-12-refund 2>/dev/null; G checkout -q feat/PAY-12-refund
story PAY-12 yes no
pe() {  # pe <agent> <payload> : pre-edit decision
  rm -rf "$R/.git/aidlc-dedupe"; printf '%s' "$2" | CLAUDE_PROJECT_DIR="$R" sh "$H/aidlc-hook.sh" "$1" pre-edit 2>&1
}
DENY='"permissionDecision":"deny"'
o=$(pe claude "{\"session_id\":\"s\",\"cwd\":\"$R\",\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"$F\",\"old_string\":\"- **Reviewed by**: <your name>  <date>\",\"new_string\":\"- **Reviewed by**: Claude  2026-12-17\"}}")
case "$o" in *"$DENY"*"sign-off"*) ok_ ;; *) no_ "sign-off: claude fills Reviewed by -> deny" "$o" ;; esac
o=$(pe codex "{\"session_id\":\"s\",\"cwd\":\"$R\",\"tool_name\":\"apply_patch\",\"tool_input\":{\"command\":\"*** Begin Patch\\n*** Update File: docs/work/PAY-12/story.md\\n+- **Developer review**: looks good\\n*** End Patch\"}}")
case "$o" in *deny*) ok_ ;; *) no_ "sign-off: codex patch -> deny" "$o" ;; esac
o=$(pe gemini "{\"session_id\":\"s\",\"cwd\":\"$R\",\"tool_name\":\"write_file\",\"tool_input\":{\"file_path\":\"$F\",\"content\":\"- **Developer review**: fine\\n\"}}")
case "$o" in *deny*) ok_ ;; *) no_ "sign-off: gemini write -> deny" "$o" ;; esac
o=$(pe claude "{\"session_id\":\"s\",\"cwd\":\"$R\",\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"$F\",\"old_string\":\"## 4. Edge cases\",\"new_string\":\"## 4. Edge cases\\n- none\"}}")
case "$o" in *"$DENY"*) no_ "sign-off: an unrelated edit passes" "$o" ;; *) ok_ ;; esac
story PAY-12 yes yes
o=$(pe claude "{\"session_id\":\"s\",\"cwd\":\"$R\",\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$F\",\"content\":\"# PAY-12\\n- **Developer review**: read the whole diff, removed a dead branch\\n- **Reviewed by**: Dev  2026-12-17\\n\"}}")
case "$o" in *"$DENY"*) no_ "sign-off: a rewrite keeping the person's sign-off passes" "$o" ;; *) ok_ ;; esac
G checkout -q main

# ================================================================ 4. init: CODEOWNERS, work_item_mode, CI steps
P="$T/proj"; mkdir -p "$P"; git -C "$P" init -q; git -C "$P" symbolic-ref HEAD refs/heads/main
git -C "$P" config user.email Arch@Example.com; echo '{"name":"x"}' > "$P/package.json"
sh "$A" init "$P" --yes --agents claude --ci github --tracker github --mode new --no-test >/dev/null 2>&1
grepf "init: work_item_mode enforce for a new project"  '^work_item_mode: enforce' "$P/aidlc.yaml"
grepf "init: CODEOWNERS names the architect"            '^/docs/adr/ +arch@example.com' "$P/CODEOWNERS"
grepf "init: CODEOWNERS covers aidlc.yaml"              '^/aidlc.yaml +arch@example.com' "$P/CODEOWNERS"
grepf "init: CI runs the work-item check"               'work-item-check.sh --diff' "$P/.github/workflows/aidlc.yml"
grepf "init: CI runs the role check"                    'role-check.sh --ci' "$P/.github/workflows/aidlc.yml"
[ -f "$P/.aidlc/hooks/work-item-check.sh" ] && ok_ || no_ "init: work-item-check.sh vendored"
expect "doctor: work-item check wired"                  0 "work_item_mode: enforce \(CI\)" sh "$A" doctor "$P"
expect "doctor: CODEOWNERS seen"                        0 "CODEOWNERS present"            sh "$A" doctor "$P"

rm -rf "$T"
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
