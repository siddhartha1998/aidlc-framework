#!/bin/sh
# doc-check.sh — "which of my changes are undocumented?", on demand.
#
# The Stop hook answers this question for the AGENT, from the agent's own edit log. This
# answers it for a DEVELOPER, from the working tree, so it covers hand-written changes the
# agent never saw. Same mapping, different source of truth -- which is the point: a
# developer who wants the check should be able to run it without an agent in the loop.
#
# Reports; never blocks anything. Run it whenever: sh .claude/hooks/doc-check.sh
# Exit 0 = nothing outstanding, 1 = at least one feature changed without its document.

set -u
REPO=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "Not a git repository."; exit 0; }
cd "$REPO" || exit 0
. "$(dirname "$0")/aidlc-config.sh"
aidlc_load "$REPO"
[ -n "$AIDLC_FEATURE_SRC" ] || { echo "This project has no feature-document mapping (aidlc.yaml feature_source_pattern)."; exit 0; }
DOCPRE=${AIDLC_FEATURE_DOC%%\{area\}*}

# Staged, unstaged and untracked together: the question is "what have I changed on this
# branch", not "what is about to be committed".
CHANGED=$({ git diff --cached --name-only --diff-filter=ACM
            git diff --name-only --diff-filter=ACM
            git ls-files --others --exclude-standard; } 2>/dev/null | sort -u)
[ -z "$CHANGED" ] && { echo "No changes in the working tree."; exit 0; }

kebab() { sed 's/\([a-z0-9]\)\([A-Z]\)/\1-\2/g' | tr 'A-Z' 'a-z'; }

DOCS=$(printf '%s\n' "$CHANGED" | grep "^$DOCPRE" || true)
SEEN=""; MISSING=""; OK=""
for f in $CHANGED; do
  case "$f" in docs/*|*/docs/*|*.md) continue ;; esac
  aidlc_is_source "$f" || continue
  area=$(aidlc_feature_area "$f")
  [ -z "$area" ] && continue
  case " $SEEN " in *" $area "*) continue ;; esac
  SEEN="$SEEN $area"
  if printf '%s\n' "$DOCS" | grep -qx "$(aidlc_feature_doc "$area")"; then
    OK="$OK $area"
  else
    MISSING="$MISSING $area"
  fi
done

if [ -z "$SEEN" ]; then
  echo "No feature source changed - nothing to document."
  exit 0
fi

echo ""
echo "Feature areas changed on this branch"
echo "------------------------------------"
for a in $OK;      do echo "  documented    $a            ($(aidlc_feature_doc "$a"))"; done
for a in $MISSING; do echo "  OUTSTANDING   $a            $(aidlc_feature_doc "$a") not changed"; done
echo ""

[ -z "$MISSING" ] && { echo "All changed features are documented."; exit 0; }

echo "For each outstanding area, in this order:"
echo "  1. Review the code against the story's acceptance criteria and its section-4 edge cases."
echo "  2. Apply whatever that review turns up."
echo "  3. Then write docs/features/<area>.md (start from docs/features/TEMPLATE.md):"
echo "     what changed in behaviour, which criteria it satisfies, what you tested,"
echo "     and what you did NOT verify."
echo ""
echo "The document goes last on purpose - written before the review, it describes code"
echo "that is about to change."
echo ""
exit 1
