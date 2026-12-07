#!/bin/sh
# trace-check.sh — the traceability chain, checked: requirement -> AC -> test case -> test code.
#
# Every acceptance criterion a BA writes must be named by at least one test case in the QA test
# plan, and (with --tests) by at least one automated or tagged test in the code. A criterion no
# test names is a criterion nobody has proved, however finished the feature looks.
#
#   sh trace-check.sh [--story <ID>]... [--branch] [--all] [--tests] [--mode warn|enforce] [--repo <dir>]
#   sh trace-check.sh --plan [--mode warn|enforce] [--repo <dir>]
#
#   --plan       the planning half of the chain instead: BRD -> PRD -> backlog.
#                  every BR-n in brd.md is covered by >= 1 FR-n in prd.md ("Traces to")
#                  every FR-n traces to a BR-n that exists
#                  every BR-n / FR-n / NFR-n cites a source (SRC-n, or a named person/meeting)
#                  every Must FR-n has a story whose Requirement row names it (reported, never fatal:
#                  the backlog is written after the PRD)
#
#   --story ID   check this work item (repeatable)
#   --branch     check the work item named by the current branch (aidlc.yaml id_regex)
#   --all        check every story under work_dir that has acceptance criteria
#   --tests      also require each AC to be referenced from test code (trace_test_globs)
#   --mode       override aidlc.yaml trace_mode for this run (off | warn | enforce)
#
# Conventions it reads (all documented in docs/SDLC-PHASES.md):
#   story.md      section "## 3. Acceptance criteria", bullets  - **AC-n**: ...
#   test-plan.md  any table row naming a TC id and the AC ids it traces to:  | TC-4 | AC-2, AC-3 | ...
#   test code     the tag <ID>:AC-n or <ID>:TC-n anywhere in a test (name, attribute, comment)
#
# Exit: 0 = no gaps, or gaps in warn mode; 1 = gaps in enforce mode; 2 = usage error.
# POSIX sh + grep/sed/awk only, so it runs in pre-commit, CI and on a BA's laptop alike.

set -u
HOOKDIR=$(cd "$(dirname "$0")" && pwd)
. "$HOOKDIR/aidlc-config.sh"

IDS=""; BRANCH=no; ALL=no; TESTS=no; MODE=""; REPO=""; PLAN=no
while [ $# -gt 0 ]; do
  case "$1" in
    --plan)   PLAN=yes; shift ;;
    --story)  IDS="$IDS $2"; shift 2 ;;
    --branch) BRANCH=yes; shift ;;
    --all)    ALL=yes; shift ;;
    --tests)  TESTS=yes; shift ;;
    --mode)   MODE="$2"; shift 2 ;;
    --repo)   REPO="$2"; shift 2 ;;
    -h|--help) sed -n '2,30p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "trace-check: unknown argument $1" >&2; exit 2 ;;
  esac
done

REPO=${REPO:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}
REPO=$(cd "$REPO" && pwd)
aidlc_load "$REPO"
MODE=${MODE:-$AIDLC_TRACE_MODE}
case "$MODE" in off) echo "trace-check: trace_mode is off for this project."; exit 0 ;; warn|enforce) ;; *) MODE=warn ;; esac

# Planning root: walk up to an existing work_dir, else what aidlc.yaml declares.
walk=""; d="$REPO"
while [ -n "$d" ]; do
  [ -d "$d/$AIDLC_WORK_DIR" ] && { walk="$d"; break; }
  p=$(dirname "$d"); [ "$p" = "$d" ] && break; d="$p"
done
ROOT=$(aidlc_resolve_root "$walk")
WORK="$ROOT/$AIDLC_WORK_DIR"

# ================================================================ --plan: BRD -> PRD -> backlog
if [ "$PLAN" = yes ]; then
  PD="${ROOT:-$REPO}/$AIDLC_PLANNING_DIR"; BRD="$PD/brd.md"; PRD="$PD/prd.md"
  [ -f "$BRD" ] || [ -f "$PRD" ] || { echo "trace-check --plan: no brd.md or prd.md in $PD yet - nothing to check."; exit 0; }
  STORIES=$(ls "$WORK"/*/story.md 2>/dev/null)
  # One awk over every planning file. Requirement rows are table rows whose first cell is an id;
  # struck-through rows (~~BR-3~~) are retired and ignored.
  REPORT=$(awk -v brd="$BRD" -v prd="$PRD" '
    function trim(s) { gsub(/^[ \t*]+|[ \t*]+$/, "", s); return s }
    function nosrc(s) { s = trim(s); return (s == "" || s ~ /^(<|\?|TBD|tbd|-|—|n\/a)/) }
    FILENAME == brd && /^[ \t]*\|/ { split($0, c, "|"); id = trim(c[2])
      if (id ~ /^BR-[0-9]+$/ && $0 !~ /~~/) { nbr++; BR[id] = 1; BO[id] = trim(c[3]); BPRI[id] = trim(c[5]); if (nosrc(c[6])) nobr = nobr " " id } next }
    FILENAME == prd && /^[ \t]*\|/ { split($0, c, "|"); id = trim(c[2])
      if (id ~ /^(FR|NFR)-[0-9]+$/ && $0 !~ /~~/) {
        if (id ~ /^FR/) { nfr++; FR[id] = 1; PRI[id] = trim(c[5]) } else nnfr++
        tr = c[4]; while (match(tr, /BR-[0-9]+/)) { b = substr(tr, RSTART, RLENGTH); COV[b] = COV[b] " " id; TO[id] = TO[id] " " b; tr = substr(tr, RSTART + RLENGTH) }
        if (nosrc(c[6])) nofr = nofr " " id
      } next }
    FILENAME != brd && FILENAME != prd && /Requirement/ && /^[ \t]*\|/ {
      line = $0; while (match(line, /FR-[0-9]+/)) { f = substr(line, RSTART, RLENGTH); ST[f] = ST[f] " " FILENAME; if (!(f in USED)) nused++; USED[f] = 1; line = substr(line, RSTART + RLENGTH) } }
    END {
      hard = 0; soft = 0
      for (b in BR) if (!(b in COV)) { print "GAP  " b " is not covered by any FR in the PRD"; hard++ }
      for (f in TO) { n = split(TO[f], x, " "); for (i = 1; i <= n; i++) if (nbr > 0 && !(x[i] in BR)) { print "GAP  " f " traces to " x[i] ", which is not in the BRD"; hard++ } }
      if (nbr > 0) for (f in FR) if (TO[f] == "") { print "GAP  " f " traces to no BR (every FR serves a business requirement)"; hard++ }
      if (nobr != "") { print "GAP  no source cited:" nobr; hard += split(nobr, y, " ") }
      if (nofr != "") { print "GAP  no source cited:" nofr; hard += split(nofr, y, " ") }
      for (f in USED) if (nfr > 0 && !(f in FR)) { print "GAP  a story names " f ", which is not in the PRD"; hard++ }
      for (f in FR) if (PRI[f] ~ /^[Mm]ust/ && !(f in ST)) { print "TODO " f " (Must) has no story yet"; soft++ }
      printf "SUMMARY %d %d %d %d %d %d\n", nbr, nfr, nnfr, length(USED), hard, soft
    }' $( [ -f "$BRD" ] && echo "$BRD" ) $( [ -f "$PRD" ] && echo "$PRD" ) $STORIES /dev/null)
  printf '%s\n' "$REPORT" | grep -v '^SUMMARY' | sort
  set -- $(printf '%s\n' "$REPORT" | sed -n 's/^SUMMARY //p')
  echo ""
  echo "trace-check --plan: BRD ${1:-0} BR, PRD ${2:-0} FR + ${3:-0} NFR, backlog covers ${4:-0} FR. ${5:-0} gap(s), ${6:-0} Must FR without a story. Mode: $MODE."
  [ -f "$BRD" ] || echo "  (no brd.md: the PRD is checked on its own - write-brd adds the business layer)"
  [ "${5:-0}" -gt 0 ] && [ -n "${TF_BUILD:-}" ] && echo "##vso[task.logissue type=$([ "$MODE" = enforce ] && echo error || echo warning)]AIDLC plan trace: ${5} gap(s) in BRD -> PRD -> backlog"
  [ "${5:-0}" -gt 0 ] && [ "$MODE" = enforce ] && exit 1
  exit 0
fi

if [ -z "$ROOT" ] || [ ! -d "$WORK" ]; then
  echo "trace-check: no work directory ($AIDLC_WORK_DIR) reachable from $REPO - nothing to check."
  echo "  (A service repo whose stories live in a separate planning repo: check out the planning repo next to it in CI.)"
  exit 0
fi

if [ "$BRANCH" = yes ]; then
  b=${SYSTEM_PULLREQUEST_SOURCEBRANCH:-${BUILD_SOURCEBRANCH:-}}   # Azure: BUILD_SOURCEBRANCH is refs/pull/N/merge on a PR
  [ -n "$b" ] || b=$(git -C "$REPO" symbolic-ref --short HEAD 2>/dev/null || echo "")
  id=$(printf '%s' "$b" | grep -o -E -i "$AIDLC_ID_REGEX" | head -1 | tr 'a-z' 'A-Z')
  if [ -n "$id" ]; then IDS="$IDS $id"; else echo "trace-check: branch '$b' names no work item - nothing to check."; fi
fi
if [ "$ALL" = yes ]; then
  for s in "$WORK"/*/story.md; do [ -f "$s" ] && IDS="$IDS $(basename "$(dirname "$s")")"; done
fi
[ -n "$(printf '%s' "$IDS" | tr -d ' ')" ] || { [ "$BRANCH" = yes ] && exit 0; echo "trace-check: give --story <ID>, --branch or --all" >&2; exit 2; }

# Test files, once, from trace_test_globs (path globs matched against repo-relative paths).
TESTFILES=""
if [ "$TESTS" = yes ]; then
  set -f
  TESTFILES=$(git -C "$REPO" ls-files 2>/dev/null | while IFS= read -r f; do
      for g in $AIDLC_TRACE_TEST_GLOBS; do
        # shellcheck disable=SC2254
        case "$f" in $g) printf '%s\n' "$f"; break ;; esac
      done
    done)
  set +f
fi

acs_of() {  # acs_of <story.md> : AC ids in section 3, template placeholders excluded
  sed -n '/^##[[:space:]]*3[.]/,/^##[[:space:]]*4[.]/p' "$1" \
    | grep -E '^[[:space:]]*-[[:space:]]+[*][*]AC-[0-9]+[*][*]' | grep -v -E '<[a-zA-Z ]+>' \
    | grep -o -E 'AC-[0-9]+' | awk '!seen[$0]++'
}

GAPS=0; CHECKED=0
for ID in $IDS; do
  S="$WORK/$ID/story.md"; P="$WORK/$ID/test-plan.md"
  [ -f "$S" ] || { echo "[$ID] no story.md - skipped"; continue; }
  ACS=$(acs_of "$S")
  [ -n "$ACS" ] || { echo "[$ID] no acceptance criteria - skipped (the story gate deals with this)"; continue; }
  CHECKED=$((CHECKED + 1))
  n=$(printf '%s\n' "$ACS" | wc -l | tr -d ' ')
  if [ ! -f "$P" ]; then
    echo "[$ID] GAP  no test-plan.md - none of its $n acceptance criteria is traced (QA: /test-plan $ID)"
    GAPS=$((GAPS + n)); continue
  fi
  # TC rows: "TC-n <tab> AC-a AC-b", from any table row naming both.
  ROWS=$(grep -E '^[[:space:]]*\|.*TC-[0-9]+' "$P" | while IFS= read -r line; do
           tc=$(printf '%s' "$line" | grep -o -E 'TC-[0-9]+' | head -1)
           ac=$(printf '%s' "$line" | grep -o -E 'AC-[0-9]+' | tr '\n' ' ')
           [ -n "$ac" ] && printf '%s\t%s\n' "$tc" "$ac"
         done)
  missing=""; untested=""
  for AC in $ACS; do
    TCS=$(printf '%s\n' "$ROWS" | awk -F'\t' -v a="$AC" '{ n = split($2, x, " "); for (i = 1; i <= n; i++) if (x[i] == a) { print $1; break } }' | awk '!s[$0]++' | tr '\n' ' ')
    if [ -z "$(printf '%s' "$TCS" | tr -d ' ')" ]; then missing="$missing $AC"; continue; fi
    if [ "$TESTS" = yes ]; then
      pat="$ID:$AC([^0-9]|\$)"; for tc in $TCS; do pat="$pat|$ID:$tc([^0-9]|\$)"; done
      hit=""
      if [ -n "$TESTFILES" ]; then
        hit=$(cd "$REPO" && printf '%s\n' "$TESTFILES" | while IFS= read -r f; do grep -l -E -i "$pat" "$f" 2>/dev/null; done | head -1)
      fi
      [ -n "$hit" ] || untested="$untested $AC($(printf '%s' "$TCS" | sed 's/ *$//; s/ /,/g'))"
    fi
  done
  if [ -z "$missing$untested" ]; then
    echo "[$ID] ok   $n/$n acceptance criteria traced$([ "$TESTS" = yes ] && echo ' to test plan and test code' || echo ' to the test plan')"
  else
    [ -n "$missing" ]  && { echo "[$ID] GAP  no test case traces to:$missing  (add rows to $AIDLC_WORK_DIR/$ID/test-plan.md)"; GAPS=$((GAPS + $(printf '%s' "$missing" | wc -w))); }
    [ -n "$untested" ] && { echo "[$ID] GAP  no test code tagged for:$untested  (tag a test with $ID:AC-n or $ID:TC-n)"; GAPS=$((GAPS + $(printf '%s' "$untested" | wc -w))); }
  fi
done

GAPS=$(printf '%s' "$GAPS" | tr -d ' ')
echo ""
if [ "$GAPS" -eq 0 ]; then echo "trace-check: $CHECKED item(s) checked, no gaps."; exit 0; fi
echo "trace-check: $CHECKED item(s) checked, $GAPS gap(s). Mode: $MODE."
[ -n "${TF_BUILD:-}" ] && echo "##vso[task.logissue type=$([ "$MODE" = enforce ] && echo error || echo warning)]AIDLC trace check: $GAPS acceptance criteria not traced to tests"
[ "$MODE" = enforce ] && exit 1
exit 0
