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
#
# role-check.sh --ci <base-ref> — the pull-request half. In CI the one role tied to an identity is
# the architect (an email in aidlc.yaml architects), so: every commit in the pull request that
# changes an architecture decision (ADR, design, threat model, aidlc.yaml) must be authored by an
# architect. The list is read from the TARGET branch, so a pull request cannot add its own author.
# Other roles are each person's own choice on their PC; the pull request review (CODEOWNERS /
# required reviewers) is their guarantee.
set -u
case "${1:-}" in --staged|--ci) ;; *) echo "usage: role-check.sh --staged | --ci <base-ref>" >&2; exit 2 ;; esac
. "$(dirname "$0")/aidlc-config.sh"
TOP=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
aidlc_load "$TOP"
[ "$AIDLC_ROLE_MODE" != off ] || { [ "$1" = --ci ] && echo "role-check: off (role_mode in aidlc.yaml)"; exit 0; }

if [ "$1" = --ci ]; then
  BASE=${2:-}; [ -n "$BASE" ] || { echo "usage: role-check.sh --ci <base-ref>" >&2; exit 2; }
  ARCH=$(git -C "$TOP" show "$BASE:aidlc.yaml" 2>/dev/null | sed -n 's/^architects:[[:space:]]*//p' | head -1 | sed 's/[[:space:]]#.*$//' | tr -d '\r' | tr 'A-Z,' 'a-z ')
  [ -n "$ARCH" ] || ARCH=$(printf '%s' "$AIDLC_ARCHITECTS" | tr 'A-Z,' 'a-z ')
  BAD=""
  for c in $(git -C "$TOP" log --no-merges --format=%H "$BASE..HEAD" 2>/dev/null); do
    e=$(git -C "$TOP" log -1 --format=%ae "$c" | tr 'A-Z' 'a-z')
    case " $ARCH " in *" $e "*) continue ;; esac
    for f in $(git -C "$TOP" diff-tree --no-commit-id --name-only -r "$c"); do
      aidlc_role_kind "$f" ""
      [ "$AIDLC_KIND" = arch ] && BAD="$BAD
    $(printf '%s' "$c" | cut -c1-8) $e: $f"
    done
  done
  if [ -z "$BAD" ]; then echo "role-check: no architecture decision changed by anyone outside aidlc.yaml architects"; exit 0; fi
  [ "$AIDLC_ROLE_MODE" = enforce ] && v="fails" || v="WARNING (role_mode: warn - not failing the build)"
  echo "role-check $v: architecture decisions (ADR, design, threat model, aidlc.yaml) changed by commits whose author is not in the target branch's aidlc.yaml architects (${ARCH:-none listed}):"
  printf '%s\n' "$BAD" | sed '/^$/d'
  echo "  An architect makes or approves these changes. To add an architect, an architect changes aidlc.yaml architects in its own pull request."
  [ -n "${TF_BUILD:-}" ] && echo "##vso[task.logissue type=$([ "$AIDLC_ROLE_MODE" = enforce ] && echo error || echo warning)]AIDLC role check: architecture decisions changed by a non-architect"
  [ "$AIDLC_ROLE_MODE" = enforce ] && exit 1
  exit 0
fi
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
