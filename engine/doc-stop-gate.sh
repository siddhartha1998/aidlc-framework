#!/bin/sh
# doc-stop-gate.sh — refuses to let the agent finish a turn in which it changed code but
# never wrote down what the change means. What is owed depends on the ISSUE TYPE:
#
#   Story / Task / Sub-Task   a change-log entry in docs/features/<area>.md
#   Bug                       the same, PLUS the root cause analysis in bug.md section 6
#   Improvement / Refactor    the existing docs/features/<area>.md brought up to date
#   Epic                      nothing -- an epic branch cannot reach here, it writes no code
#
# It enforces an ORDER as much as an artefact: review the code, apply what the review finds,
# and only then document it. A document written before the review describes code that is
# about to change, so the gate asks for it last.
#
# ORDER WITHIN THE SESSION MATTERS TOO. An earlier version asked only whether the document
# appeared anywhere in the session log, which meant documenting once early satisfied every
# later change to that area for the rest of the session -- the exact opposite of the point.
# It now compares POSITIONS in the log: the document must have been written after the last
# source edit it describes.
#
# The commit hooks check code quality only, because git cannot tell agent-written code from
# hand-written code and hand-written code must not be blocked. Here the distinction is free:
# every path in the session log was written by the agent, by definition.
#
# It checks that the document MOVED, never that the edit was any good -- no script reads for
# that. Review is still where quality is decided; this only guarantees there is something to
# review.

set -u
PAYLOAD=$(cat)
REPO="${CLAUDE_PROJECT_DIR:-$(pwd)}"
. "$(dirname "$0")/aidlc-config.sh"
aidlc_load "$REPO"

# Honour the re-entry flag, or a document the agent cannot satisfy loops the turn forever.
printf '%s' "$PAYLOAD" | grep -q '"stop_hook_active"[[:space:]]*:[[:space:]]*true' && exit 0

SID=$(printf '%s' "$PAYLOAD" | grep -o '"session_id"[[:space:]]*:[[:space:]]*"[^"]*"' | head -1 \
      | sed 's/.*:[[:space:]]*"//; s/"$//')
[ -n "$SID" ] || SID=nosession
LOG="$REPO/.git/aaid-edits/$SID.txt"
[ -f "$LOG" ] || exit 0

HOOKDIR=$(dirname "$0")
[ -f "$HOOKDIR/issue-type.sh" ] && . "$HOOKDIR/issue-type.sh" || exit 0

BRANCH=$(git -C "$REPO" symbolic-ref --short HEAD 2>/dev/null || echo "")
ID=$(printf '%s' "$BRANCH" | grep -o -E -i "${AIDLC_ID_REGEX:-[A-Za-z]+-[0-9]+(-[0-9]+)*}" | head -1 | tr 'a-z' 'A-Z')

# A declared exemption stands down the WHOLE gate, not just the half of it that runs before
# the code is written. Letting an exempted hotfix through PreToolUse and then blocking it at
# the end demanding documents is the kind of inconsistency that gets hooks switched off.
read_override "$REPO"
case "$OVR_STATE" in
  id)     ID="$OVR_ID" ;;
  exempt) exit 0 ;;
esac

# Resolve the type only once the id is known: the id is authoritative (BUG-0001 is a bug
# on any branch) and the branch prefix is the fallback.
resolve_type "$BRANCH" "$ID"

ROOT=""; DIR="$REPO"
while [ "$DIR" != "/" ] && [ -n "$DIR" ]; do
  [ -d "$DIR/$AIDLC_WORK_DIR" ] && { ROOT="$DIR"; break; }
  P=$(dirname "$DIR"); [ "$P" = "$DIR" ] && break; DIR="$P"
done
ROOT=$(aidlc_resolve_root "$ROOT")   # walk-up result, else aidlc.yaml planning_root

kebab() { sed 's/\([a-z0-9]\)\([A-Z]\)/\1-\2/g' | tr 'A-Z' 'a-z'; }

# ---------------------------------------------------------------- stale-document detection
# Walk the log in order, remembering the position of the last source edit per area and the
# last document edit per area. A document older than the code it describes is stale, which
# is indistinguishable from never having been written.
N=0; SRCPOS=""; DOCPOS=""
# Which source paths map to which feature document comes from aidlc.yaml
# (feature_source_pattern / feature_doc_path). DataPlane learned why this must be anchored: a
# loose "any Features/ folder" match swept in backend C# namespace folders and demanded the
# frontend's documents for backend-only work, five turns running. A gate that cries wolf is one
# people learn to click past. A service that documents elsewhere sets feature_source_pattern empty.
DOCPRE=${AIDLC_FEATURE_DOC%%\{area\}*}; DOCSUF=${AIDLC_FEATURE_DOC##*\{area\}}
while IFS= read -r f; do
  N=$((N + 1))
  case "$f" in
    */"$DOCPRE"*"$DOCSUF")
      a=${f##*/"$DOCPRE"}; a=${a%"$DOCSUF"}
      case "$a" in */*|"") ;; *) DOCPOS="$DOCPOS $a:$N" ;; esac ;;
    */docs/*|*.md) : ;;
    *)
      if aidlc_is_source "$f"; then
        a=$(aidlc_feature_area "$f")
        [ -n "$a" ] && SRCPOS="$SRCPOS $a:$N"
      fi ;;
  esac
done < "$LOG"

last_pos() {  # last_pos <list> <area>
  printf '%s' "$1" | tr ' ' '\n' | grep "^$2:" | sed "s|^$2:||" | sort -n | tail -1
}

AREAS=$(printf '%s' "$SRCPOS" | tr ' ' '\n' | sed 's|:.*||' | grep -v '^$' | sort -u)
MISSING=""
for a in $AREAS; do
  s=$(last_pos "$SRCPOS" "$a"); d=$(last_pos "$DOCPOS" "$a")
  if [ -z "$d" ] || [ "$d" -lt "$s" ]; then MISSING="$MISSING $a"; fi
done

# ---------------------------------------------------------------- research: the findings
# Spike code is expected to be thrown away, so no feature document is owed for it -- what is
# owed is the answer to the question the spike was opened to settle. Demanding a feature
# change-log for code nobody intends to keep would be the gate asking for a lie.
if [ "$DOC_KIND" = findings ]; then
  MISSING=""
  if [ -n "$ROOT" ] && [ -n "$ID" ]; then
    RESDOC="$ROOT/$AIDLC_WORK_DIR/$ID/research.md"
    RESTPL="$ROOT/$AIDLC_TEMPLATES_DIR/research-template.md"
    if [ -f "$RESDOC" ]; then
      sec5() { sed -n '/^##[[:space:]]*5[.]/,/^##[[:space:]]*6[.]/p' "$1" | sed '1d' | tr -d '[:space:]'; }
      HAVE=$(sec5 "$RESDOC")
      L=$(printf '%s' "$HAVE" | tr -cd 'A-Za-z' | wc -c | tr -d ' ')
      if { [ -f "$RESTPL" ] && [ "$HAVE" = "$(sec5 "$RESTPL")" ]; } || [ "${L:-0}" -lt 40 ]; then
        REASON="This is a RESEARCH item ($ID). No feature document is owed - spike code is
expected to be thrown away - but the findings are.

Write section 5 of $RESDOC: what you learned, what you ruled out and why, what it costs, and
the recommendation. Say plainly if the answer is that you still do not know; a spike that ends
undecided is a result, and an honest one is worth more than a confident guess.

Then finish the turn."
        aidlc_process_block_stop "$REASON"
        exit 0
      fi
    fi
  fi
  exit 0
fi

# ---------------------------------------------------------------- bug: the RCA
# A fix with no root cause recorded is a fix nobody can learn from, and the commonest way the
# same defect comes back. Compared against the template rather than guessed at from prose:
# identical means nobody has written in it.
RCA_OWED=""
if [ "$DOC_KIND" = rca ] && [ -n "$ROOT" ] && [ -n "$ID" ]; then
  BUGDOC="$ROOT/$AIDLC_WORK_DIR/$ID/bug.md"
  BUGTPL="$ROOT/$AIDLC_TEMPLATES_DIR/bug-template.md"
  if [ -f "$BUGDOC" ]; then
    sec6() { sed -n '/^##[[:space:]]*6[.]/,/^##[[:space:]]*7[.]/p' "$1" | sed '1d' | tr -d '[:space:]'; }
    HAVE=$(sec6 "$BUGDOC")
    LETTERS=$(printf '%s' "$HAVE" | tr -cd 'A-Za-z' | wc -c | tr -d ' ')
    if [ -f "$BUGTPL" ] && [ "$HAVE" = "$(sec6 "$BUGTPL")" ]; then RCA_OWED=yes
    elif [ "${LETTERS:-0}" -lt 40 ]; then RCA_OWED=yes
    fi
  fi
fi

[ -z "$MISSING" ] && [ -z "$RCA_OWED" ] && exit 0

LIST=""
for a in $MISSING; do LIST="$LIST
  - $(aidlc_feature_doc "$a")"; done

case "$DOC_KIND" in
  rca)
    WHAT="This is a BUG branch ($BRANCH), so two things are owed."
    ASK="  A. The root cause analysis in $ROOT/$AIDLC_WORK_DIR/$ID/bug.md section 6:
     what the root cause actually was - not the null reference, but why the value was null
     and why nothing prevented it; why it was not caught; how long it was live; and what
     stops it recurring. A test that fails without the fix is the minimum there.
  B. The feature document(s) below, if any."
    ;;
  update)
    WHAT="This is an IMPROVEMENT branch ($BRANCH). Behaviour is meant to be unchanged, but
the code the document describes has moved, so the document has to move with it."
    ASK="  Bring the existing document up to date: file and symbol names it references, the
  Business rules table if a rule moved, and a change-log line saying what was restructured
  and why. If behaviour genuinely did not change, say that in the entry explicitly."
    ;;
  *)
    WHAT="You changed feature source this turn and its document is older than the code."
    ASK="  Write or update them, starting from docs/features/TEMPLATE.md if none exists."
    ;;
esac

REASON="$WHAT$LIST

Before ending this turn, in this order:

  1. REVIEW the code you just wrote. Check it against the acceptance criteria in the
     description and the edge cases - not just that it compiles. Tenant isolation, error
     paths, concurrency, the cases the description said would be awkward.
  2. APPLY whatever the review turns up. A review that changes nothing is usually a review
     that did not happen.
  3. THEN write the documentation:
$ASK
     Record what changed in behaviour (not file names), which criteria it satisfies, what
     you tested and what that proved, and what you did NOT verify.
  4. Then finish the turn.

The document comes last on purpose. Written before the review it describes code that is
about to change, and then nobody updates it. If the change genuinely carries no behaviour -
a rename, a formatting pass - say so plainly in your reply rather than writing a hollow
entry."

aidlc_process_block_stop "$REASON"
exit 0
