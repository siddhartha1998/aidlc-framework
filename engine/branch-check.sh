#!/bin/sh
# branch-check.sh — the branch standard at commit time, for people and agents alike.
#
# Run by .githooks/pre-commit. A commit on a branch whose name breaks the project's branch standard
# (branch_prefixes and branch_require_id in aidlc.yaml) is refused, with the reason and a fix. The
# same rule (aidlc_branch_check in aidlc-config.sh) refuses the agent creating such a branch
# (bash-guard.sh) and the pull request (work-item-check.sh). No branch_prefixes: nothing checked.
#
#   branch-check.sh                    the current branch
#   branch-check.sh --branch <name>    any name (tests, local use)
set -u
HOOKDIR=$(cd "$(dirname "$0")" && pwd)
. "$HOOKDIR/aidlc-config.sh"
BR=""
[ "${1:-}" = --branch ] && BR=${2:-}
[ -n "$BR" ] || BR=$(git symbolic-ref --short HEAD 2>/dev/null) || exit 0   # detached HEAD: rebase, bisect
TOP=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
unset AIDLC_PRELOADED_FILE; aidlc_load "$TOP"
aidlc_branch_check "$BR" && exit 0
echo "[branch] This branch's name does not follow the branch standard (docs/standards/GIT-STANDARD.md):"
echo "    $AIDLC_BRANCH_WHY"
echo "    Rename it, then commit again:  git branch -m <new-name>"
exit 1
