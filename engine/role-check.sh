#!/bin/sh
# role-check.sh --staged — the commit-time half of per-person roles (aidlc.yaml role_mode).
#
# The agent's hooks already refuse edits outside the person's role. This covers what a person
# commits by hand, with the same rules (engine/aidlc-config.sh, aidlc_role_allows):
#   architect  everything        dev  all but architecture decisions (ADRs, designs, threat
#   models, aidlc.yaml)          qa   test code and documents        ba pm ops  documents only
#
# A merge, cherry-pick, revert or rebase is skipped: it brings in other people's reviewed work,
# not this person's change. git commit --no-verify skips any hook, so the guarantee is the
# pull request: branch policy with path-based required reviewers (docs/guides/tech-lead.md).
set -u
[ "${1:-}" = --staged ] || { echo "usage: role-check.sh --staged" >&2; exit 2; }
. "$(dirname "$0")/aidlc-config.sh"
TOP=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
aidlc_load "$TOP"
[ "$AIDLC_ROLE_MODE" != off ] || exit 0
GD=$(git rev-parse --absolute-git-dir 2>/dev/null)
for m in MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD rebase-merge rebase-apply; do [ -e "$GD/$m" ] && exit 0; done

aidlc_role "$TOP"
BAD=$(git diff --cached --name-only --diff-filter=ACMRD | while IFS= read -r f; do
  [ -n "$f" ] || continue
  aidlc_role_allows "$AIDLC_ROLE" "$TOP/$f" "$TOP" || printf '    %s - %s\n' "$f" "$AIDLC_ROLE_WHY"
done)
[ -n "$BAD" ] || exit 0

[ "$AIDLC_ROLE_MODE" = enforce ] && v="refused" || v="WARNING (role_mode: warn - not refused yet)"
echo "[pre-commit] Role check $v. Your role on this PC is $AIDLC_ROLE, and these files are outside it:"
printf '%s\n' "$BAD"
echo "  Leave these changes to that role: unstage them (git restore --staged <file>) and say what"
echo "  should change in the story or PR. If you hold that role, choose it: aidlc role <role>."
[ -n "$AIDLC_ROLE_NOTE" ] && echo "  $AIDLC_ROLE_NOTE"
[ "$AIDLC_ROLE_MODE" = enforce ] && exit 1
exit 0
