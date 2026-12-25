#!/bin/sh
# work-item-check.sh — CI: every pull request is tied to a work item, and a person signed it off.
#
# The agent's hooks refuse to write code without acceptance criteria, but they bind only an agent
# that runs them. Code typed by hand, written in an agent without hooks, or committed with
# --no-verify reaches the pull request unchecked. This is the same rule where nobody can skip it:
#   1. branch   the source branch is <type>/<ID>-<slug>; chore/docs/ci/build/style/refactor/...
#               (improvements) may omit the id. With branch_prefixes set, the prefix is one of
#               them and the slug is lower case with hyphens (aidlc_branch_check). Integration branches (main, develop, release/*)
#               and dependency bots are not checked.
#   2. item     a story/task/bug branch has its description (work_dir/<ID>/story.md or bug.md);
#               a story has at least one written acceptance criterion; an epic branch has no code.
#   3. commits  every commit in the pull request follows the commit-msg rule (a work-item id,
#               except chore/docs/ci/build/style, merges, reverts and fixups).
#   4. review   when the pull request changes code, the description's Implementation record has
#               "Developer review" and "Reviewed by" filled in - by the person, not the agent.
#   5. plan     with plan_gate on, code has an implementation plan the developer approved, unchanged
#               since (enforce: a problem; observe / warn: a note).
# work_item_mode in aidlc.yaml: off | warn (report) | enforce (fail the build).
#
#   work-item-check.sh --diff <base-ref>                 CI
#   work-item-check.sh --diff <base-ref> --branch <name> tests, local use
set -u
HOOKDIR=$(cd "$(dirname "$0")" && pwd)
. "$HOOKDIR/aidlc-config.sh"
. "$HOOKDIR/issue-type.sh"
BASE=""; BR=""
while [ $# -gt 0 ]; do
  case "$1" in
    --diff) BASE=$2; shift 2 ;;
    --branch) BR=$2; shift 2 ;;
    *) shift ;;
  esac
done
[ -n "$BASE" ] || { echo "usage: work-item-check.sh --diff <base-ref> [--branch <name>]" >&2; exit 2; }
TOP=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
unset AIDLC_PRELOADED_FILE; aidlc_load "$TOP"
MODE=$AIDLC_WORK_ITEM_MODE
case "$MODE" in off) echo "work-item-check: off (work_item_mode in aidlc.yaml)"; exit 0 ;; esac

# The source branch: Azure (SYSTEM_PULLREQUEST_SOURCEBRANCH; BUILD_SOURCEBRANCH is
# refs/pull/N/merge on a PR), GitHub (GITHUB_HEAD_REF), GitLab (CI_MERGE_REQUEST_SOURCE_BRANCH_NAME).
[ -n "$BR" ] || BR=${SYSTEM_PULLREQUEST_SOURCEBRANCH:-${GITHUB_HEAD_REF:-${CI_MERGE_REQUEST_SOURCE_BRANCH_NAME:-${BUILD_SOURCEBRANCH:-}}}}
[ -n "$BR" ] || BR=$(git -C "$TOP" symbolic-ref --short HEAD 2>/dev/null || echo "")
BR=${BR#refs/heads/}

PROBLEMS=""; NOTES=""
problem() { PROBLEMS="$PROBLEMS
  - $1"; }
note() { NOTES="$NOTES
  ($1)"; }

finish() {
  echo "work-item-check: branch '$BR' - $1"
  [ -n "$NOTES" ] && printf '%s\n' "$NOTES" | sed '/^$/d'
  if [ -z "$PROBLEMS" ]; then echo "  OK"; exit 0; fi
  printf '%s\n' "$PROBLEMS" | sed '/^$/d'
  echo "A pull request must trace to a work item with acceptance criteria, and the developer signs it"
  echo "off in the Implementation record (docs/standards/GIT-STANDARD.md, the dev workflows)."
  [ -n "${TF_BUILD:-}" ] && echo "##vso[task.logissue type=$([ "$MODE" = enforce ] && echo error || echo warning)]AIDLC work item: $(printf '%s' "$PROBLEMS" | sed '/^$/d' | wc -l | tr -d ' ') problem(s)"
  [ "$MODE" = enforce ] && exit 1
  echo "(work_item_mode: warn - not failing the build)"
  exit 0
}

case "$BR" in
  ""|HEAD) note "no source branch known (not a pull request build?) - branch and work item not checked"; BR="?" ;;
  main|master|develop|development|trunk|release/*|releases/*|dependabot/*|renovate/*|snyk-*|imgbot/*)
    echo "work-item-check: '$BR' is an integration or dependency-bot branch - not checked"; exit 0 ;;
esac

# ---- what the pull request changes
CHANGED=$(git -C "$TOP" diff --name-only "$BASE...HEAD" 2>/dev/null || git -C "$TOP" diff --name-only "$BASE" HEAD 2>/dev/null)
CODE=""
for f in $CHANGED; do
  case "$f" in .aidlc/*|.githooks/*) continue ;; esac
  aidlc_is_source "$f" && { CODE=$f; break; }
done

# ---- 3. commits (also run for a branch we could not name)
if [ -x "$TOP/.githooks/commit-msg" ] || [ -f "$TOP/.githooks/commit-msg" ]; then
  TMSG=$(mktemp 2>/dev/null || echo "${TMPDIR:-/tmp}/aidlc-wic-$$")
  for c in $(git -C "$TOP" log --no-merges --format=%H "$BASE..HEAD" 2>/dev/null); do
    git -C "$TOP" log -1 --format=%B "$c" > "$TMSG"
    if ! (cd "$TOP" && sh .githooks/commit-msg "$TMSG") >/dev/null 2>&1; then
      problem "commit $(printf '%s' "$c" | cut -c1-8) \"$(git -C "$TOP" log -1 --format=%s "$c" | cut -c1-60)\" does not follow the commit standard (type: subject, with the work-item id)"
    fi
  done
  rm -f "$TMSG"
else
  note "no .githooks/commit-msg in the repository - commit messages not checked"
fi
[ "$BR" = "?" ] && finish "commits checked"

# ---- 1. branch
aidlc_branch_check "$BR" || problem "$AIDLC_BRANCH_WHY"
ID=$(printf '%s' "$BR" | grep -o -E -i "${AIDLC_ID_REGEX:-[A-Za-z]+-[0-9]+(-[0-9]+)*}" | head -1 | tr 'a-z' 'A-Z')
resolve_type "$BR" "$ID"
if [ "$CODE_ALLOWED" = no ]; then
  [ -n "$CODE" ] && problem "$TYPE branch with code ($CODE): an epic is broken into stories first - build each on its own <type>/<ID>-<slug> branch"
  finish "$TYPE ${ID:-}"
fi
if [ "$NEEDS_DESC" = no ]; then finish "$TYPE${ID:+ $ID} - no description required"; fi
if [ -z "$ID" ]; then
  problem "the branch names no work item: rename it <type>/<ID>-<slug> (e.g. feat/PAY-12-refunds)$([ "$TYPE" = Unknown ] && echo ", with a known type prefix")"
  finish "$TYPE"
fi

# ---- 2. the description
ROOT=${AIDLC_PLANNING_ROOT:-$TOP}
case "$ROOT" in /*|[A-Za-z]:*) ;; *) ROOT="$TOP/$ROOT" ;; esac
_pr=$(sed -n 's/^planning_root:[[:space:]]*//p' "$TOP/aidlc.yaml" 2>/dev/null | head -1 | sed 's/[[:space:]]#.*$//' | tr -d '\r')
case "$_pr" in ""|.|./) ;; *) [ -n "$AIDLC_PLANNING_ROOT" ] || ROOT="$TOP/$_pr" ;; esac   # configured, not checked out
if [ ! -d "$ROOT/$AIDLC_WORK_DIR" ]; then
  note "the work directory ($AIDLC_WORK_DIR) is not in this checkout - its stories live in the planning repository; check that repository out next to this one in CI to check them here"
  finish "$TYPE $ID (branch and commits checked)"
fi
DESC=$(desc_path "$ROOT" "$DESC_KIND" "$ID")
if [ ! -f "$DESC" ]; then
  problem "no description for $ID: expected ${DESC#"$TOP"/} - write it (write-story / raise-bug workflow) before the code is merged"
  finish "$TYPE $ID"
fi
if [ "$DESC_KIND" = story ]; then
  ACS=$(sed -n '/^##[[:space:]]*3[.]/,/^##[[:space:]]*4[.]/p' "$DESC" | grep -E '^[[:space:]]*-[[:space:]]+[*][*]AC-[0-9]+[*][*]' | grep -c -v -E '<[a-zA-Z ]+>' || true)
  [ "${ACS:-0}" -ge 1 ] || problem "${DESC#"$TOP"/} has no written acceptance criteria (section 3 is still the template)"
fi

# ---- 4. the developer's sign-off, when code changed
# field <name> : the value after "- **<name>**:", continuation lines included, until the next field
field() {
  awk -v k="$1" '{ sub(/\r$/, "") }
    index($0, "**" k "**:") { on = 1; v = substr($0, index($0, "**" k "**:") + length(k) + 5); next }
    on && (/^[[:space:]]*-[[:space:]]+[*][*]/ || /^#/) { exit }
    on { v = v " " $0 }
    END { gsub(/^[[:space:]]+|[[:space:]]+$/, "", v); print v }' "$DESC"
}
if [ -n "$CODE" ] && [ "$DESC_KIND" != research ]; then
  for k in "Developer review" "Reviewed by"; do
    v=$(field "$k")
    case "$v" in
      ""|"<"*) problem "\"$k\" in the Implementation record of ${DESC#"$TOP"/} is empty - the developer reads the diff and writes what they checked (explain-change helps); the agent never fills it" ;;
    esac
  done
elif [ -z "$CODE" ]; then
  note "no source code changed - the developer review is not required"
fi

# ---- 5. the implementation plan, when code changed (plan_gate)
# Approved by the person before the code, and unchanged since: the fingerprint in plan.md must
# still match its content. A problem only with plan_gate: enforce; a note in observe and warn.
if [ -n "$CODE" ] && [ -f "$HOOKDIR/plan-gate.sh" ]; then
  . "$HOOKDIR/plan-gate.sh"
  if plan_applies "$DESC_KIND"; then
    plan_status "$ROOT" "$ID" ci
    _pr=${PLAN#"$TOP"/}; _pm=""
    case "$PLAN_STATE" in
      missing) _pm="no approved implementation plan: $_pr does not exist - the agent writes it (plan-change) and the developer approves it before the code is written" ;;
      draft)   _pm="the implementation plan $_pr is not approved (Plan approved by is empty) - the developer approves it by typing approve plan in the agent's chat" ;;
      stale)   _pm="the implementation plan $_pr changed after it was approved (approved $PLAN_FP, now $PLAN_NOW) - the developer reads the current version and approves it" ;;
    esac
    if [ -n "$_pm" ]; then
      if [ "$AIDLC_PLAN_MODE" = enforce ]; then problem "$_pm"; else note "plan_gate: $AIDLC_PLAN_MODE - $_pm"; fi
    fi
  fi
fi
finish "$TYPE $ID"
