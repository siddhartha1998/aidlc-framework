#!/bin/sh
# design-check.sh — architecture enforcement: a change to high_risk_paths must point at a design.
#
# A pull request that touches a high-risk path (aidlc.yaml high_risk_paths: auth, tenancy,
# payments, crypto, migrations ...) passes when ANY of these holds:
#   1. the PR itself adds or changes an ADR (adr_dir) or a threat model (*threat-model*.md);
#   2. a commit message in the PR names an ADR that exists:            "ADR-0007" / "ADR-7";
#   3. the branch's story (work_dir/<ID>/story.md) names an existing ADR, or the story folder
#      holds a threat-model.md.
# Otherwise: design_mode warn prints the finding; enforce fails the build.
#
#   design-check.sh --diff <base-ref>      CI: the files changed between <base-ref> and HEAD
#   design-check.sh --files "<f1> <f2>"    the given paths (tests, local use)
#
# WHY CI AND NOT A HOOK: an ADR is often written after the first spike commit. Asking for it while
# the agent is typing would block exploration; asking for it before merge is what matters.

set -u
HOOKDIR=$(cd "$(dirname "$0")" && pwd)
. "$HOOKDIR/aidlc-config.sh"
BASE=""; FILES=""
while [ $# -gt 0 ]; do
  case "$1" in
    --diff)  BASE=$2; shift 2 ;;
    --files) FILES=$2; shift 2 ;;
    *) shift ;;
  esac
done
TOP=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
unset AIDLC_PRELOADED_FILE; aidlc_load "$TOP"

case "$AIDLC_DESIGN_MODE" in off) echo "design-check: off (design_mode in aidlc.yaml)"; exit 0 ;; esac
[ -n "$AIDLC_HIGH_RISK" ] || { echo "design-check: high_risk_paths is empty in aidlc.yaml - nothing to check"; exit 0; }

if [ -z "$FILES" ]; then
  [ -n "$BASE" ] || { echo "usage: design-check.sh --diff <base-ref> | --files \"<paths>\"" >&2; exit 2; }
  FILES=$(git -C "$TOP" diff --name-only "$BASE...HEAD" 2>/dev/null || git -C "$TOP" diff --name-only "$BASE" HEAD)
fi

# Glob -> anchored ERE: ** crosses folders, * and ? do not. Case-insensitive match (Auth/ = auth/).
glob_re() {
  printf '%s' "$1" | sed -e 's/[].[+^$(){}|\\]/\\&/g' -e 's#\*\*/#@D@#g' -e 's#\*\*#@A@#g' \
    -e 's#\*#[^/]*#g' -e 's#?#[^/]#g' -e 's#@D@#(.*/)?#g' -e 's#@A@#.*#g'
}
RE=""; set -f
for g in $AIDLC_HIGH_RISK; do RE="$RE${RE:+|}^$(glob_re "$g")\$"; done
set +f
RISKY=$(printf '%s\n' $FILES | grep -i -E "$RE" || true)
[ -n "$RISKY" ] || { echo "design-check: no high-risk path changed"; exit 0; }

ADR_DIR=${AIDLC_ADR_DIR%/}
adr_exists() {  # adr_exists <number> : a file in adr_dir whose name carries that number
  n=$(printf '%s' "$1" | sed 's/^0*//'); [ -n "$n" ] || n=0
  for f in "$TOP/$ADR_DIR"/*.md; do
    [ -f "$f" ] || continue
    b=$(basename "$f" | sed -n -E 's/^(ADR-?)?0*([0-9]+).*/\2/p')
    [ "$b" = "$n" ] && return 0
  done
  return 1
}
cited_adr() {  # cited_adr <text> : 0 when the text names an existing ADR
  for n in $(printf '%s' "$1" | grep -o -i -E 'ADR[- ]?[0-9]+' | grep -o -E '[0-9]+'); do
    adr_exists "$n" && { EVIDENCE="names ADR-$n"; return 0; }
  done
  return 1
}

EVIDENCE=""
# 1. the PR adds or changes a design document
D=$(printf '%s\n' $FILES | grep -E "^$ADR_DIR/.+\.md$|threat-model[^/]*\.md$" | head -1)
[ -n "$D" ] && EVIDENCE="changes $D"

# 2. a commit message names an existing ADR
if [ -z "$EVIDENCE" ] && [ -n "$BASE" ]; then
  cited_adr "$(git -C "$TOP" log --format='%s %b' "$BASE..HEAD" 2>/dev/null)" && EVIDENCE="a commit $EVIDENCE"
fi

# 3. the branch's story names an existing ADR, or its folder holds a threat model
if [ -z "$EVIDENCE" ]; then
  BR=${BUILD_SOURCEBRANCH:-${GITHUB_HEAD_REF:-${CI_MERGE_REQUEST_SOURCE_BRANCH_NAME:-$(git -C "$TOP" rev-parse --abbrev-ref HEAD 2>/dev/null)}}}
  BR=${BR#refs/heads/}
  ID=$(printf '%s' "$BR" | grep -o -E -i "$AIDLC_ID_REGEX" | head -1 | tr 'a-z' 'A-Z')
  ROOT=${AIDLC_PLANNING_ROOT:-$TOP}
  if [ -n "$ID" ] && [ -d "$ROOT/$AIDLC_WORK_DIR/$ID" ]; then
    S="$ROOT/$AIDLC_WORK_DIR/$ID"
    if [ -f "$S/threat-model.md" ]; then EVIDENCE="story $ID has a threat model"
    elif [ -f "$S/story.md" ] && cited_adr "$(cat "$S/story.md")"; then EVIDENCE="story $ID $EVIDENCE"; fi
  fi
fi

if [ -n "$EVIDENCE" ]; then
  echo "design-check: high-risk paths changed, and the design is recorded ($EVIDENCE):"
  printf '  %s\n' $RISKY
  exit 0
fi

echo "design-check: this change touches high-risk paths with no ADR or threat model behind it:"
printf '  %s\n' $RISKY
echo "Record the design decision, then reference it:"
echo "  - write an ADR (write-adr workflow) into $ADR_DIR/, or a threat model (threat-model workflow);"
echo "  - and name it in a commit message or the story (\"ADR-0007\"), or include it in this PR."
[ "$AIDLC_DESIGN_MODE" = enforce ] && exit 1
echo "(design_mode: warn - not failing the build)"
exit 0
