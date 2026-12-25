#!/bin/sh
# run-git-standard.sh — the git conventions, configurable in aidlc.yaml and checked everywhere:
#   aidlc_branch_check (branch_prefixes, branch_require_id), the agent creating or renaming a branch
#   (bash-guard), pre-commit on the current branch, the PR (work-item-check), commit-msg
#   (commit_types, commit_require_id, commit_max_length, commit_pattern), and what init writes.
# usage: run-git-standard.sh <framework-root>
set -u
# Never touch this PC's real PATH, shell startup files or user variables from a test.
export AIDLC_NO_PATH=1 AIDLC_PATH_WINDOWS=no
FW=$(cd "$1" && pwd); A="$FW/bin/aidlc"; H="$FW/engine"
T=$(mktemp -d 2>/dev/null || echo "${TMPDIR:-/tmp}/aidlc-git-$$"); mkdir -p "$T"
pass=0; fail=0
ok_()  { pass=$((pass+1)); }
no_()  { fail=$((fail+1)); echo "FAIL [$1] ${2:-}"; }
has()  { if [ -e "$2" ]; then ok_; else no_ "$1" "missing ${2#$T/}"; fi; }
grepf(){ if grep -q -E -- "$2" "$3" 2>/dev/null; then ok_; else no_ "$1" "/$2/ not in ${3#$T/}"; fi; }
G() { git -C "$R" -c core.autocrlf=false -c core.hooksPath=/dev/null -c user.name=t -c user.email=t@example.com "$@"; }

# A repository with the engine vendored, as aidlc init leaves it.
mkrepo() {  # mkrepo <dir> <aidlc.yaml content>
  R=$1; mkdir -p "$R/.aidlc/hooks" "$R/.githooks" "$R/docs/work"; git -C "$R" init -q; git -C "$R" config core.autocrlf false; git -C "$R" symbolic-ref HEAD refs/heads/main
  cp "$H"/*.sh "$R/.aidlc/hooks/"
  cp "$FW/standards/git/commit-msg" "$R/.githooks/commit-msg"; cp "$FW/standards/pre-commit" "$R/.githooks/pre-commit"
  printf '%s\n' "$2" > "$R/aidlc.yaml"
  echo x > "$R/README.md"; G add -A; G commit -qm "chore: start"
}
STD='id_regex: [0-9]{3,}
id_shape_types: no
work_dir: docs/work
source_extensions: ts
branch_prefixes: feature bugfix fix hotfix refactor docs test release chore task subtask epic spike
branch_require_id: yes
commit_types: feat fix refactor perf test docs build ci chore revert style
commit_require_id: feat fix
commit_max_length: 72'

# ================================================================ 1. aidlc_branch_check
mkrepo "$T/std" "$STD"
bc() {  # bc <want: ok|bad> <branch> [repo]
  out=$(cd "${3:-$T/std}" && . .aidlc/hooks/aidlc-config.sh && aidlc_load . && { aidlc_branch_check "$2" && echo OK || echo "BAD $AIDLC_BRANCH_WHY"; })
  case "$1:$out" in ok:OK|bad:BAD*) ok_ ;; *) no_ "branch $1: $2" "$out" ;; esac
}
for b in feature/1234-merchant-onboarding bugfix/1235-transaction-timeout fix/1236-idempotency-validation \
         hotfix/1237-payment-routing-failure refactor/database-layer refactor/1238-database-layer docs/api-reference \
         test/terminal-registration chore/update-dependencies release/2.1.0 task/1239-seed-data spike/1240-queue-options \
         main master develop dependabot/npm/lodash-4; do bc ok "$b"; done
for b in feature/merchant-onboarding bugfix/transaction-timeout feat/1234-refund Feature/1234-refund \
         feature/1234-Merchant-Onboarding feature/1234 feature/1234_merchant feature/1234-merchant--onboarding \
         merchant-onboarding release/V2 wip/1234-x; do bc bad "$b"; done
out=$(cd "$T/std" && . .aidlc/hooks/aidlc-config.sh && aidlc_load . && aidlc_branch_check feature/merchant-onboarding; printf '%s' "$AIDLC_BRANCH_WHY")
case "$out" in *"feature/1234-merchant-onboarding"*) ok_ ;; *) no_ "branch: the refusal suggests a name with the id" "$out" ;; esac
out=$(cd "$T/std" && . .aidlc/hooks/aidlc-config.sh && aidlc_load . && aidlc_branch_check feat/1234-refund; printf '%s' "$AIDLC_BRANCH_WHY")
case "$out" in *"not an allowed branch prefix"*feature*) ok_ ;; *) no_ "branch: the refusal lists the prefixes" "$out" ;; esac

mkrepo "$T/noid" "$(printf '%s\n' "$STD" | sed 's/^branch_require_id: yes/branch_require_id: no/')"
bc ok feature/merchant-onboarding "$T/noid"; bc ok bugfix/transaction-timeout "$T/noid"; bc bad feat/merchant "$T/noid"

mkrepo "$T/old" 'id_regex: [A-Za-z]+-[0-9]+(-[0-9]+)*'           # an aidlc.yaml from before: nothing checked
bc ok feat/PAY-12-refund "$T/old"; bc ok anything-goes "$T/old"

mkrepo "$T/jira" "$(printf '%s\n' "$STD" | sed 's/^id_regex: .*/id_regex: [A-Z][A-Z0-9]+-[0-9]+/')"
bc ok feature/PAY-123-refund-api "$T/jira"; bc bad feature/refund-api "$T/jira"

# ================================================================ 2. the agent creating a branch (bash-guard)
guard() {  # guard <want: allow|ask|deny> <command> [repo]
  r=${3:-$T/std}
  got=$(printf '{"session_id":"t","tool_name":"Bash","tool_input":{"command":"%s"},"cwd":"%s"}' "$2" "$r" | CLAUDE_PROJECT_DIR="$r" sh "$H/bash-guard.sh" 2>&1)
  d=allow; case "$got" in *'"deny"'*) d=deny ;; *'"ask"'*) d=ask ;; esac
  [ "$d" = "$1" ] && ok_ || no_ "guard $1: $2" "$(printf '%s' "$got" | cut -c1-240)"
}
guard deny  "git checkout -b feature/merchant-onboarding"
guard allow "git checkout -b feature/1234-merchant-onboarding origin/main"
guard deny  "git switch -c feat/1234-refund"
guard allow "git switch -c docs/api-reference"
guard deny  "git switch --create=Hotfix/1237-x"
guard deny  "git branch -m feat/1234-refund"
guard allow "git branch -m feature/1234-refund"
guard deny  "git branch wip-stuff"
guard allow "git branch bugfix/1235-transaction-timeout main"
guard ask   "git branch -d feat/old"
guard deny  "git worktree add -b Feature/x ../wt"
guard allow "git checkout main"
guard allow "git fetch origin && git switch -c chore/update-dependencies origin/main"
guard deny  "git fetch origin && git checkout -b feature/1234-Refund"
guard allow "git checkout -b feat/PAY-12-x" "$T/old"
out=$(printf '{"session_id":"t","tool_name":"Bash","tool_input":{"command":"git checkout -b feature/refund"},"cwd":"%s"}' "$T/std" | CLAUDE_PROJECT_DIR="$T/std" sh "$H/bash-guard.sh" 2>&1)
case "$out" in *"feature/1234-refund"*) ok_ ;; *) no_ "guard: the refusal suggests a valid name" "$out" ;; esac

# ================================================================ 3. pre-commit on the current branch
R="$T/std"
pc() {  # pc <want-rc> <branch>
  G checkout -q main; G branch -q -D "$2" 2>/dev/null; G checkout -q -b "$2"
  echo "$2" >> "$R/README.md"; G add README.md
  out=$(cd "$R" && sh .githooks/pre-commit 2>&1); rc=$?
  [ "$rc" -eq "$1" ] && ok_ || no_ "pre-commit rc=$1 on $2" "rc=$rc $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"
  G commit -qm "docs: note" >/dev/null 2>&1
}
pc 1 feature/merchant-onboarding
pc 0 feature/1234-merchant-onboarding
pc 0 docs/api-reference
pc 1 Feature/1234-x
G checkout -q main

# ================================================================ 4. the pull request (work-item-check)
cat >> "$R/aidlc.yaml" <<'EOF'
work_item_mode: enforce
EOF
G add -A; G commit -qm "chore: work items"
story() { mkdir -p "$R/docs/work/$1"; printf '# %s\n\n## 3. Acceptance criteria\n\n- **AC-1**: **Given** a refund **When** asked **Then** it is paid\n\n## Implementation record\n\n- **Developer review**: read the diff\n- **Reviewed by**: Dev  2026-12-24\n' "$1" > "$R/docs/work/$1/story.md"; }
wic() {  # wic <want-rc> <pattern> <branch>
  G checkout -q main; G branch -q -D "$3" 2>/dev/null; G checkout -q -b "$3"
  story 1234; mkdir -p "$R/src"; echo "export const x = '$3'" > "$R/src/x.ts"; G add -A; G commit -qm "feat(refunds): refund a payment (#1234)"
  out=$(cd "$R" && sh "$H/work-item-check.sh" --diff main --branch "$3" 2>&1); rc=$?
  if [ "$rc" -eq "$1" ] && printf '%s' "$out" | grep -q -E -- "$2"; then ok_; else no_ "work-item-check $3" "rc=$rc $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"; fi
}
wic 0 "OK" feature/1234-refund
wic 1 "not an allowed branch prefix" feat/1234-refund
wic 1 "lower case" feature/1234-Refund
G checkout -q main

# ================================================================ 5. commit-msg
msg() {  # msg <want-rc> <repo> <message>
  printf '%b' "$3" > "$2/MSG"; out=$(cd "$2" && sh .githooks/commit-msg MSG 2>&1); rc=$?
  [ "$rc" -eq "$1" ] && ok_ || no_ "commit-msg rc=$1 ($(basename "$2")): $3" "$(printf '%s' "$out" | head -3 | tr '\n' '|')"
  # a refusal explains itself (a crashing hook also exits 1)
  if [ "$1" -eq 1 ]; then case "$out" in *"[commit-msg]"*"Expected:"*) ok_ ;; *) no_ "commit-msg explains the refusal: $3" "$(printf '%s' "$out" | head -3 | tr '\n' '|')" ;; esac; fi
  case "$out" in *"syntax error"*|*"command not found"*) no_ "commit-msg runs cleanly: $3" "$out" ;; esac
}
S=$T/std
msg 0 "$S" "feat(identity): Add new feature for processing payments (#1234)"
msg 0 "$S" "fix: stop the Safari login loop (#1235)"
msg 0 "$S" "feat(refunds): restore the card balance\n\nRefs: 1234"
msg 0 "$S" "docs: explain the refund flow"
msg 0 "$S" "refactor(db): split the data layer"
msg 0 "$S" "chore(deps): update dependencies"
msg 0 "$S" "feat(api)!: drop the v1 endpoints (#1236)"
msg 1 "$S" "feat(identity): add a feature with no work item"
msg 1 "$S" "fix: no id here"
msg 1 "$S" "feature: x (#1234)"
msg 1 "$S" "Feat: x (#1234)"
msg 1 "$S" "updated stuff"
msg 1 "$S" "feat: $(printf '%080d' 0) (#1234)"
msg 0 "$S" "Merge branch 'main' into feature/1234-x"

mkrepo "$T/custom" "id_regex: [A-Z]+-[0-9]+
commit_types: feat fix chore
commit_require_id:
commit_max_length: 50"
msg 0 "$T/custom" "feat: no work item needed here"
msg 1 "$T/custom" "docs: docs is not a type in this project"
msg 1 "$T/custom" "fix: $(printf '%050d' 0)"

mkrepo "$T/pattern" "id_regex: [A-Z]+-[0-9]+
commit_pattern: '^[A-Z]+-[0-9]+ [A-Z].+$'
commit_require_id:"
msg 0 "$T/pattern" "PAY-12 Add the refund endpoint"
msg 1 "$T/pattern" "feat: add the refund endpoint"

msg 1 "$T/old" "refactor: tidy"                                   # before the keys: the old rule
msg 0 "$T/old" "feat(pay): PAY-12 refund a payment"
msg 0 "$T/old" "docs: notes"

# ================================================================ 6. init writes the defaults and CONTRIBUTING.md
I="$T/init"; mkdir -p "$I/src"; git -C "$I" init -q; echo '{"name":"x"}' > "$I/package.json"
sh "$A" init "$I" --yes --structure single --agents claude --ci github >/dev/null 2>&1
grepf "init: branch_prefixes"     '^branch_prefixes: feature bugfix fix hotfix refactor docs test release chore' "$I/aidlc.yaml"
grepf "init: branch_require_id"   '^branch_require_id: yes' "$I/aidlc.yaml"
grepf "init: commit_types"        '^commit_types: feat fix refactor perf test docs build ci chore revert style' "$I/aidlc.yaml"
grepf "init: commit_require_id"   '^commit_require_id: feat fix$' "$I/aidlc.yaml"
grepf "init: commit_max_length"   '^commit_max_length: 72' "$I/aidlc.yaml"
has   "init: CONTRIBUTING.md"     "$I/CONTRIBUTING.md"
grepf "init: CONTRIBUTING filled" 'aidlc join' "$I/CONTRIBUTING.md"
if grep -q '{{[A-Z_]*}}' "$I/CONTRIBUTING.md" 2>/dev/null; then no_ "init: CONTRIBUTING has no placeholders"; else ok_; fi
grepf "init: GIT-STANDARD prefixes" 'feature/' "$I/docs/standards/GIT-STANDARD.md"
grepf "init: GIT-STANDARD commit form" '\(#<ID>\)' "$I/docs/standards/GIT-STANDARD.md"
has   "init: branch-check.sh vendored" "$I/.aidlc/hooks/branch-check.sh"
grepf "init: pre-commit runs the branch check" 'branch-check\.sh' "$I/.githooks/pre-commit"
grepf "init: commit-msg reads the settings" 'commit_types' "$I/.githooks/commit-msg"
out=$(cd "$I" && sh .aidlc/hooks/branch-check.sh --branch feature/no-id 2>&1); rc=$?
[ "$rc" -eq 1 ] && printf '%s' "$out" | grep -q "git branch -m" && ok_ || no_ "branch-check.sh refuses and says how to rename" "rc=$rc $out"
(cd "$I" && sh .aidlc/hooks/branch-check.sh --branch feature/1234-ok >/dev/null 2>&1) && ok_ || no_ "branch-check.sh accepts a good name"

# a project set up before 0.11: an unchanged old commit-msg is replaced, an edited one is proposed,
# and its pre-commit gains the branch check - all on an init re-run
echo "# ours" > "$T/keep.md"; cp "$T/keep.md" "$I/CONTRIBUTING.md"
if OLD=$(git -C "$FW" show a544634:standards/git/commit-msg 2>/dev/null) && [ -n "$OLD" ]; then
  printf '%s\n' "$OLD" > "$I/.githooks/commit-msg"
  grep -v 'branch-check' "$I/.githooks/pre-commit" > "$T/pc" && cp "$T/pc" "$I/.githooks/pre-commit"
  sh "$A" init "$I" --yes >/dev/null 2>&1
  grepf "upgrade: unchanged old commit-msg replaced" 'commit_types' "$I/.githooks/commit-msg"
  grepf "upgrade: pre-commit gains the branch check" 'branch-check\.sh' "$I/.githooks/pre-commit"
  { printf '%s\n' "$OLD"; echo "# our tweak"; } > "$I/.githooks/commit-msg"
  sh "$A" init "$I" --yes >/dev/null 2>&1
  grepf "upgrade: edited commit-msg kept" '^# our tweak$' "$I/.githooks/commit-msg"
  has   "upgrade: new commit-msg proposed beside it" "$I/.githooks/commit-msg.aidlc-proposed"
else
  sh "$A" init "$I" --yes >/dev/null 2>&1
fi
grepf "init: re-run keeps the team's CONTRIBUTING.md" '^# ours$' "$I/CONTRIBUTING.md"

rm -rf "$T"
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
