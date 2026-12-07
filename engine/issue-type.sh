# issue-type.sh — the one place that decides what kind of work this is.
#
# Sourced by story-gate.sh, prompt-gate.sh and doc-stop-gate.sh. It exists as its own file
# because three hooks disagreeing about whether something is a Bug or an Improvement would be
# worse than any one of them being wrong: the developer would be blocked by one rule and told
# about another.
#
# TWO SIGNALS, AND WHICH WINS
#
# The WORK-ITEM ID is authoritative: BUG-0001 is a bug whatever branch it sits on. The BRANCH
# PREFIX is the fallback, for an id that carries no type of its own, and the only signal at all
# before an id exists.
#
# Id prefixes group the flat implementation/ directory without subfolders. Subfolders were
# considered and rejected: aaid hard-codes implementation/<ID>/ in six slash commands and the
# CLI with no path setting, so a grouped tree would be re-flattened by every framework command
# and have to be tidied by hand forever. A sorted listing of prefixed ids groups itself, and
# nothing upstream has to be fought.
#
#   E-03-06     Story        (three segments; already encodes its epic)
#   E-03        Epic         (two segments)
#   TASK-0001   Task
#   SUB-0001    Sub-Task
#   BUG-0001    Bug
#   IMP-0001    Improvement
#   RES-0001    Research
#
# resolve_type sets:
#   TYPE          Epic | Story | Task | Sub-Task | Bug | Improvement | Research | Unknown
#   CODE_ALLOWED  yes | no          -- may the agent write source at all
#   NEEDS_DESC    yes | no          -- must a description exist first
#   DESC_KIND     story | bug | research | none
#   DOC_KIND      changelog | rca | update | findings | none

_set() { TYPE="$1"; CODE_ALLOWED="$2"; NEEDS_DESC="$3"; DESC_KIND="$4"; DOC_KIND="$5"; }

# Returns 0 when the id carried a type, 1 when it did not.
resolve_type_from_id() {
  case "$1" in
    BUG-*|bug-*)
      # A bug owes the SYMPTOM up front, not criteria -- nobody can write acceptance criteria
      # for behaviour they have not diagnosed. Afterwards it owes the root cause, which is the
      # part that stops a recurrence.
      _set Bug         yes yes bug      rca ;;
    IMP-*|imp-*)
      # Behaviour is meant to be unchanged, so there is nothing to specify in advance. The
      # document still has to move, because the code it describes did.
      _set Improvement yes no  none     update ;;
    RES-*|res-*)
      # A spike. Code is allowed and is expected to be thrown away, so it owes no feature
      # document -- what it owes is an answer to the question it was opened to settle.
      _set Research    yes yes research findings ;;
    TASK-*|task-*)   _set Task        yes yes story changelog ;;
    SUB-*|sub-*)     _set Sub-Task    yes yes story changelog ;;
    *)
      # Projects whose ids carry no type (Jira ABC-12, Azure DevOps 12345) set
      # id_shape_types: no -- the branch prefix then decides. Otherwise ABC-12 reads as an epic.
      [ "${AIDLC_ID_SHAPE:-yes}" = yes ] || return 1
      # No type prefix: fall back on shape. E-03-06 is a story within epic E-03; E-03 is the
      # epic itself, and an epic's criteria live in its children, so code against it has none.
      segs=$(printf '%s' "$1" | awk -F- '{print NF}')
      if [ "${segs:-0}" -ge 3 ]; then _set Story yes yes story changelog; return 0; fi
      if [ "${segs:-0}" -eq 2 ]; then _set Epic  no  no  none  none;      return 0; fi
      return 1 ;;
  esac
  return 0
}

resolve_type_from_branch() {
  case "$1" in
    epic/*|epics/*)                 _set Epic        no  no  none     none ;;
    feat/*|feature/*|story/*)       _set Story       yes yes story    changelog ;;
    task/*)                         _set Task        yes yes story    changelog ;;
    subtask/*|sub-task/*)           _set Sub-Task    yes yes story    changelog ;;
    fix/*|bug/*|bugfix/*|hotfix/*|defect/*)
                                    _set Bug         yes yes bug      rca ;;
    spike/*|research/*|poc/*)       _set Research    yes yes research findings ;;
    refactor/*|improve/*|improvement/*|chore/*|perf/*|style/*|build/*|ci/*|test/*|docs/*)
                                    _set Improvement yes no  none     update ;;
    *)
      # An unrecognised prefix falls back to the STRICTEST rule, not the loosest. A typo in a
      # branch name must not be a way to opt out of having a description.
      _set Unknown     yes yes story    changelog ;;
  esac
}

# resolve_type <branch> [id] -- id wins when it carries a type.
# Sets TYPE_SOURCE so a caller can explain which signal decided, and TYPE_MISMATCH when the
# branch prefix disagrees with the id. A mismatch is not fatal: the id is right and the branch
# is merely misleading, which is worth saying once rather than blocking over.
resolve_type() {
  TYPE_SOURCE=branch; TYPE_MISMATCH=""
  _id="${2:-}"
  if [ -n "$_id" ] && resolve_type_from_id "$_id"; then
    TYPE_SOURCE=id
    _idtype="$TYPE"
    resolve_type_from_branch "$1"
    [ "$TYPE" = "$_idtype" ] || [ "$TYPE" = Unknown ] || TYPE_MISMATCH="branch says $TYPE, $_id says $_idtype"
    resolve_type_from_id "$_id"
  else
    resolve_type_from_branch "$1"
  fi
}

# Where the description for this work should live. Flat, because the framework writes flat.
desc_path() {
  case "$2" in
    bug)      printf '%s/%s/%s/bug.md' "$1" "${AIDLC_WORK_DIR:-aaid_artifacts/implementation}" "$3" ;;
    research) printf '%s/%s/%s/research.md' "$1" "${AIDLC_WORK_DIR:-aaid_artifacts/implementation}" "$3" ;;
    story)    printf '%s/%s/%s/story.md' "$1" "${AIDLC_WORK_DIR:-aaid_artifacts/implementation}" "$3" ;;
    *)        printf '' ;;
  esac
}

TYPE_HELP="Work-item id prefixes (they group the flat implementation/ directory):
  E-03-06     Story        description + acceptance criteria
  E-03        Epic         no code - break it into stories or tasks first
  TASK-0001   Task         description + acceptance criteria
  SUB-0001    Sub-Task     description + acceptance criteria
  BUG-0001    Bug          issue description required, RCA required afterwards
  IMP-0001    Improvement  no description needed, existing document must be updated
  RES-0001    Research     the question required, findings required afterwards

Branch:  <prefix>/<ID>-<slug>   e.g. fix/BUG-0001-safari-login-loop
Prefixes: epic/ feat/ task/ subtask/ fix/ spike/ refactor/ (plus the usual synonyms).
The id decides the rules; the branch prefix only matters when the id carries no type."

# read_override <service-root> -- the ONE parser for .aaid-story, shared by all three gates.
#
# Two uses of the file, with different rules:
#   1. An ID override (first line is a work-item id): names the story when the branch cannot.
#      Harmless -- it only chooses WHICH description the gates check. No expiry needed.
#   2. An EXEMPTION (first line is a free-text reason): stands every gate down. That is a
#      bypass, so it must carry an expiry line, and an expired or undated one is ignored:
#
#        Hotfix for prod login outage, INC-4471
#        expires: 2026-11-30
#
# The AGENT can never write this file -- story-gate.sh and bash-guard.sh both refuse it. An
# exemption is a human decision, and a guardrail the guarded party can switch off is advice.
#
# Sets: OVR_STATE = none | id | exempt | expired | undated
#       OVR_ID, OVR_REASON, OVR_EXPIRES
read_override() {
  OVR_STATE=none; OVR_ID=""; OVR_REASON=""; OVR_EXPIRES=""
  _f="$1/.aaid-story"
  [ -f "$_f" ] || return 0
  _line=$(head -1 "$_f" | tr -d '\r')
  OVR_ID=$(printf '%s' "$_line" | grep -o -E -i "^(${AIDLC_ID_REGEX:-[A-Za-z]+-[0-9]+(-[0-9]+)*})" | head -1 | tr 'a-z' 'A-Z')
  if [ -n "$OVR_ID" ]; then OVR_STATE=id; return 0; fi
  [ -n "$_line" ] || return 0
  OVR_REASON="$_line"
  OVR_EXPIRES=$(grep -i -E '^[[:space:]]*expires:' "$_f" | head -1 | tr -d '\r' \
                | grep -o -E '[0-9]{4}-[0-9]{2}-[0-9]{2}' | head -1)
  if [ -z "$OVR_EXPIRES" ]; then OVR_STATE=undated; return 0; fi
  _today=$(date +%Y%m%d); _exp=$(printf '%s' "$OVR_EXPIRES" | tr -d '-')
  if [ "$_exp" -lt "$_today" ]; then OVR_STATE=expired; else OVR_STATE=exempt; fi
}

# A sentence explaining why an exemption was NOT honoured, for the gates to append.
override_note() {
  case "$OVR_STATE" in
    undated) printf '%s' "Note: .aaid-story declares an exemption ($OVR_REASON) but has no expiry line, so it is ignored. Add a line  expires: YYYY-MM-DD  - a person must do this, not the agent." ;;
    expired) printf '%s' "Note: the .aaid-story exemption ($OVR_REASON) expired on $OVR_EXPIRES and is ignored. Delete the file, or a person may renew it with a new expires: date." ;;
    *) printf '' ;;
  esac
}
