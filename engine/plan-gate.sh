#!/bin/sh
# plan-gate.sh — the implementation-plan gate: the agent writes a plan, the person approves it,
# and only then does the agent write code, and only in the files the plan names.
#
#   <ID>/plan.md   options weighed (performance, scalability, maintainability), the chosen approach,
#                  the files to change, the tests, the risks. Written by the agent (/plan-change),
#                  refined with the developer in chat.
#   approve plan   the person types this in the agent's chat. The prompt hook, not the agent,
#                  stamps plan.md (Plan approved by, Plan fingerprint) and records the approval
#                  in .git/aidlc-plans/<ID>.
#
# Used three ways:
#   . plan-gate.sh                 library: story-gate.sh (before each code edit), prompt-gate.sh
#                                  (the plan's state on every prompt), work-item-check.sh (CI)
#   plan-gate.sh --approve         the dispatcher, when the person's prompt approves the plan
#                                  (stdin: the canonical prompt payload; prints hook JSON)
#
# WHY THE APPROVAL COMES FROM THE PROMPT: the prompt is the one thing in a session that only the
# person writes. A tool call, a file or a command output can say "approved"; none of them is a
# prompt. The agent can not write the approval itself either: the dispatcher refuses an edit that
# writes Plan approved by / Plan fingerprint, and .git/ (where the record lives) is protected
# against edits and shell writes alike.
#
# WHY A FINGERPRINT: an approval is of a TEXT, not of a file name. Once the plan changes - a new
# file, another approach - it is a different plan, and the person has not seen it. The fingerprint
# is the plan's content (the two approval lines left out), so any change withdraws the approval.
#
# plan_gate in aidlc.yaml: off | observe | warn | enforce. Missing = observe (an older project only
# logs what the gate would have refused until it chooses to switch it on).
# POSIX sh + awk + git. No jq, node or python.

# ---------------------------------------------------------------- reading a plan
# plan_sec <file> <n> : the written lines of section "## n." - headings of other sections, template
# hints (> quotes, <!-- comments -->, <hint paragraphs> over several lines) and lines still holding
# a <placeholder> left out. A placeholder starts lower-case and is not glued to a word, so code
# such as List<Order> or Map<K, V> counts as written.
plan_sec() {
  tr -d '\r' < "$1" | awk -v n="$2" '
    /^##[ \t]/ { on = ($0 ~ ("^##[ \t]*" n "[.]")); hint = 0; next }
    !on { next }
    hint { if ($0 ~ />[ \t]*$/) hint = 0; next }
    /^[ \t]*</ && !/>[ \t]*$/ { hint = 1; next }
    /^[ \t]*>/ || /<!--/ { next }
    /(^|[^A-Za-z0-9_])<[a-z.][^>]*>/ { next }
    { print }'
}
_plan_letters() { tr -cd 'A-Za-z' | wc -c | tr -d ' '; }

# plan_files <file> : the paths section 4 lists, one per line (the first `code` of each bullet,
# else its first word).
plan_files() {
  plan_sec "$1" 4 | awk '
    /^[ \t]*[-*+][ \t]/ {
      l = $0; sub(/^[ \t]*[-*+][ \t]+/, "", l)
      if (match(l, /`[^`]+`/)) p = substr(l, RSTART + 1, RLENGTH - 2)
      else { p = l; sub(/[ \t].*$/, "", p) }
      sub(/^\.\//, "", p); gsub(/\\/, "/", p)
      if (p != "" && p !~ /^(none|n\/a|-)$/) print p
    }'
}

# plan_field <file> <approved by|fingerprint> : the value of **Plan <name>**:
plan_field() {
  tr -d '\r' < "$1" | sed -n "s/^[[:space:]]*[-*]\{0,1\}[[:space:]]*\*\*Plan $2\*\*:[[:space:]]*//p" \
    | head -1 | sed 's/[[:space:]]*$//'
}

# plan_fingerprint <file> : the plan's content, the two approval lines left out (12 hex digits).
plan_fingerprint() {
  tr -d '\r' < "$1" | grep -v -E '\*\*Plan (approved by|fingerprint)\*\*' | git hash-object --stdin 2>/dev/null | cut -c1-12
}

# plan_validate <file> : PLAN_PROBLEMS, one per line; empty = the plan is complete enough to approve.
plan_validate() {
  PLAN_PROBLEMS=""
  _pp() { PLAN_PROBLEMS="$PLAN_PROBLEMS${PLAN_PROBLEMS:+
}  - $1"; }
  _s1=$(plan_sec "$1" 1 | _plan_letters)
  [ "${_s1:-0}" -ge 20 ] || _pp "section 1 (Goal and scope) is empty: what the change must achieve, and which acceptance criteria it covers"
  _s2=$(plan_sec "$1" 2)
  _no=$(printf '%s\n' "$_s2" | grep -c -E '^###[[:space:]]+Option' || true)
  [ "${_no:-0}" -ge 2 ] || _pp "section 2 (Options considered) has ${_no:-0} option(s): weigh at least two genuinely different approaches before choosing one"
  _np=$(printf '%s\n' "$_s2" | grep -c -E '\*\*Performance\*\*:[[:space:]]*[^[:space:]]' || true)
  _ns=$(printf '%s\n' "$_s2" | grep -c -E '\*\*Scalability\*\*:[[:space:]]*[^[:space:]]' || true)
  { [ "${_np:-0}" -ge 2 ] && [ "${_ns:-0}" -ge 2 ]; } || _pp "section 2: every option needs its Performance and Scalability written (cost per call, data and load growth) - that is how the better one is chosen"
  _s3=$(plan_sec "$1" 3 | _plan_letters)
  [ "${_s3:-0}" -ge 40 ] || _pp "section 3 (Chosen approach) is empty: which option, and why it beats the others"
  [ -n "$(plan_files "$1")" ] || _pp "section 4 (Files to change) lists no files: name every file to create, change or delete, tests included"
  _s5=$(plan_sec "$1" 5 | _plan_letters)
  [ "${_s5:-0}" -ge 15 ] || _pp "section 5 (Tests) is empty: which tests prove each acceptance criterion"
  return 0
}

# ---------------------------------------------------------------- the plan's state
# plan_status <root> <id> : PLAN (path), PLAN_STATE and, once approved, PLAN_BY / PLAN_FP.
#   missing     no plan.md
#   draft       written, not approved
#   stale       approved, then changed: the person has not seen this version
#   unrecorded  plan.md says approved, but this clone has no record of the person approving it
#               (approved on another PC, or the lines were written without the prompt)
#   approved    approved here, unchanged since
#
# The record (.git/aidlc-plans/<ID>) is "<fingerprint> <hash of plan.md as stamped> <approver>".
# The common case - the plan is exactly the file the person approved - costs one git hash-object
# per edit; only a plan that differs is read and fingerprinted to say how it differs.
plan_gitdir() {  # plan_gitdir <dir> : PLAN_GD, the git dir of the repository holding <dir>
  if [ -d "$1/.git" ]; then PLAN_GD="$1/.git"
  else PLAN_GD=$(git -C "$1" rev-parse --absolute-git-dir 2>/dev/null) || PLAN_GD=""; fi
}
plan_status() {  # plan_status <root> <id> [ci]
  PLAN="$1/$AIDLC_WORK_DIR/$2/plan.md"; PLAN_BY=""; PLAN_FP=""; PLAN_NOW=""; PLAN_REC=""
  [ -f "$PLAN" ] || { PLAN_STATE=missing; return 0; }
  if [ "${3:-}" != ci ]; then
    plan_gitdir "$1"; [ -n "$PLAN_GD" ] && PLAN_REC="$PLAN_GD/aidlc-plans/$2"
    if [ -n "$PLAN_REC" ] && [ -f "$PLAN_REC" ]; then
      read -r _rfp _rwhole PLAN_BY < "$PLAN_REC"
      if [ "$(git hash-object --no-filters -- "$PLAN" 2>/dev/null)" = "$_rwhole" ]; then
        PLAN_FP=$_rfp; PLAN_NOW=$_rfp; PLAN_STATE=approved; return 0
      fi
    fi
  fi
  PLAN_BY=$(plan_field "$PLAN" "approved by")
  case "$PLAN_BY" in ""|"<"*) PLAN_BY=""; PLAN_STATE=draft; return 0 ;; esac
  PLAN_FP=$(plan_field "$PLAN" fingerprint)
  PLAN_NOW=$(plan_fingerprint "$PLAN")
  if [ "$PLAN_NOW" != "$PLAN_FP" ]; then PLAN_STATE=stale; return 0; fi
  if [ "${3:-}" = ci ]; then PLAN_STATE=approved; else PLAN_STATE=unrecorded; fi   # CI has no clone-local record
  return 0
}

# plan_covers <plan> <abs file> <root> [service root] : 0 = section 4 lists the file. An entry is a
# path (relative to the repository or to the planning root), a folder (ending in /), or a glob.
plan_covers() {
  _pc_r1=${2#"$3"/}; _pc_r2=$_pc_r1; [ -n "${4:-}" ] && _pc_r2=${2#"$4"/}
  set -f
  for _pe in $(plan_files "$1"); do
    _pe=${_pe%/}
    # shellcheck disable=SC2254
    case "$_pc_r1" in $_pe|$_pe/*|*/$_pe) set +f; return 0 ;; esac
    # shellcheck disable=SC2254
    case "$_pc_r2" in $_pe|$_pe/*|*/$_pe) set +f; return 0 ;; esac
  done
  set +f; return 1
}

# plan_applies <desc kind> : does this kind of work need an approved plan? Stories, tasks and
# sub-tasks (story) and bugs do; research spikes and improvements (no description) do not.
plan_applies() {
  [ "${AIDLC_PLAN_MODE:-observe}" != off ] || return 1
  case "$1" in story|bug) return 0 ;; esac
  return 1
}

# plan_message <id> : the refusal / reminder text for PLAN_STATE, in PLAN_MSG.
plan_message() {
  _how="Run the plan-change workflow: think through at least two approaches (performance,
scalability, maintainability), choose the best, and write $PLAN with the files to change and the
tests. Show the person a short summary and refine it with them. They approve it by typing
    approve plan
in this chat. Never write the Plan approved by or Plan fingerprint lines yourself."
  case "$PLAN_STATE" in
    missing) PLAN_MSG="Blocked by the plan gate: $1 has no implementation plan yet, so no code may be
written for it. The developer sees what will change before it changes.

$_how" ;;
    draft) plan_validate "$PLAN"
      PLAN_MSG="Blocked by the plan gate: the implementation plan for $1 is not approved yet.
Plan: $PLAN
${PLAN_PROBLEMS:+Still missing before it can be approved:
$PLAN_PROBLEMS
}
Show the person the plan (options weighed, the choice, the files, the tests) and refine it with
them. Code waits until they type:  approve plan" ;;
    stale) PLAN_MSG="Blocked by the plan gate: the implementation plan for $1 changed after it was approved
(approved $PLAN_FP, now $PLAN_NOW). The person approved a different text.

Tell them what changed in $PLAN and why, then ask them to approve it again:  approve plan" ;;
    unrecorded) PLAN_MSG="Blocked by the plan gate: $PLAN says it is approved (by $PLAN_BY), but this clone
has no record of the person approving it - it was approved on another PC, or the approval lines
were written without them. Ask the person to read the plan and type:  approve plan" ;;
    *) PLAN_MSG="" ;;
  esac
}

# ---------------------------------------------------------------- approving (from the prompt)
_plan_json() { printf '%s' "$1" | tr -d '"\\' | awk '{ if (NR>1) printf "\\n"; printf "%s", $0 }'; }
_plan_block() { printf '{"decision":"block","reason":"%s"}\n' "$(_plan_json "$1")"; exit 0; }
_plan_ctx() {
  printf '{"systemMessage":"%s","hookSpecificOutput":{"hookEventName":"UserPromptSubmit","additionalContext":"%s"}}\n' \
    "$(_plan_json "$1")" "$(_plan_json "$2")"; exit 0
}

# plan_stamp <file> <name> <fingerprint> : write the approval lines (replace, or append a section).
plan_stamp() {
  _tmp="$1.aidlc-tmp"
  tr -d '\r' < "$1" | awk -v by="$2" -v fp="$3" '
    /\*\*Plan approved by\*\*:/ { sub(/\*\*Plan approved by\*\*:.*$/, "**Plan approved by**: " by); a = 1 }
    /\*\*Plan fingerprint\*\*:/ { sub(/\*\*Plan fingerprint\*\*:.*$/, "**Plan fingerprint**: " fp); f = 1 }
    { print }
    END {
      if (!a || !f) print "\n## 7. Approval\n"
      if (!a) print "- **Plan approved by**: " by
      if (!f) print "- **Plan fingerprint**: " fp
    }' > "$_tmp" && mv "$_tmp" "$1"
}

plan_approve_main() {
  set -u
  REPO="${CLAUDE_PROJECT_DIR:-$(pwd)}"
  HOOKDIR=$(dirname "$0")
  . "$HOOKDIR/aidlc-config.sh"
  aidlc_load "$REPO"
  [ "${AIDLC_PLAN_MODE:-observe}" = off ] && _plan_ctx "[aidlc] The plan gate is off in aidlc.yaml (plan_gate) - there is no plan to approve." \
    "[aidlc plan] The person typed approve plan, but plan_gate is off in aidlc.yaml: approvals are not recorded. Carry on with their request."
  ROOT=""; DIR="$REPO"
  while [ "$DIR" != "/" ] && [ -n "$DIR" ]; do
    [ -d "$DIR/$AIDLC_WORK_DIR" ] && { ROOT="$DIR"; break; }
    P=$(dirname "$DIR"); [ "$P" = "$DIR" ] && break; DIR="$P"
  done
  ROOT=$(aidlc_resolve_root "$ROOT")
  [ -n "$ROOT" ] || _plan_block "[aidlc plan] Nothing to approve: this project has no work directory ($AIDLC_WORK_DIR)."
  . "$HOOKDIR/issue-type.sh"
  BRANCH=$(git -C "$REPO" symbolic-ref --short HEAD 2>/dev/null || echo "")
  ID=$(printf '%s' "$BRANCH" | grep -o -E -i "${AIDLC_ID_REGEX:-[A-Za-z]+-[0-9]+(-[0-9]+)*}" | head -1 | tr 'a-z' 'A-Z')
  read_override "$REPO"
  case "$OVR_STATE" in id) ID="$OVR_ID" ;; esac
  resolve_type "$BRANCH" "$ID"
  [ -n "$ID" ] || _plan_block "[aidlc plan] Nothing to approve: branch '$BRANCH' names no work item, and a plan belongs to one."
  plan_applies "$DESC_KIND" || _plan_ctx "[aidlc] $TYPE work needs no implementation plan - nothing to approve." \
    "[aidlc plan] The person typed approve plan, but $TYPE work needs no plan. Carry on with their request."
  # The person approving must be one who may have the agent change code.
  if [ "${AIDLC_ROLE_MODE:-off}" != off ]; then
    aidlc_role "$REPO"
    case "$AIDLC_ROLE" in architect|dev) ;;
      *) _plan_block "[aidlc plan] Your role on this PC is $AIDLC_ROLE. An implementation plan is approved by the developer (or architect) who owns the code change." ;;
    esac
  fi
  plan_status "$ROOT" "$ID"
  [ "$PLAN_STATE" = missing ] && _plan_block "[aidlc plan] There is no plan for $ID to approve yet ($PLAN).
Ask the agent to run the plan-change workflow first, read what it proposes, then type: approve plan"
  plan_validate "$PLAN"
  [ -z "$PLAN_PROBLEMS" ] || _plan_block "[aidlc plan] The plan for $ID can not be approved yet - it is not complete:
$PLAN_PROBLEMS
Ask the agent to finish it ($PLAN), then type: approve plan"
  _nm=$(git -C "$REPO" config --get user.name 2>/dev/null); _em=$(git -C "$REPO" config --get user.email 2>/dev/null)
  BY="${_nm:-unknown}${_em:+ <$_em>}, $(date '+%Y-%m-%d %H:%M')"
  plan_stamp "$PLAN" "$BY" "pending" || _plan_block "[aidlc plan] Could not write the approval into $PLAN."
  FP=$(plan_fingerprint "$PLAN")
  plan_stamp "$PLAN" "$BY" "$FP"
  plan_gitdir "$ROOT"
  if [ -n "$PLAN_GD" ]; then
    mkdir -p "$PLAN_GD/aidlc-plans" 2>/dev/null
    printf '%s %s %s\n' "$FP" "$(git hash-object --no-filters -- "$PLAN")" "$BY" > "$PLAN_GD/aidlc-plans/$ID"
  fi
  aidlc_audit "plan-approved: $ID $FP by $BY"
  _plan_ctx "[aidlc] Plan for $ID approved ($FP). The agent may now implement it." \
"[aidlc plan] The person approved the implementation plan for $ID (fingerprint $FP): $PLAN
Implement exactly this plan now: the approach in section 3, only the files in section 4, the tests
in section 5. If you find you need another file or another approach, stop and say so: update the
plan and ask the person to approve it again (approve plan) - any change to plan.md withdraws the
approval. Do not edit the Plan approved by / Plan fingerprint lines."
}

# Run (not sourced): $0 is this file. Sourced, $0 and $1 are the caller's, so both are checked.
case "${0##*/}" in
  plan-gate.sh) [ "${1:-}" = --approve ] && { cat > /dev/null; plan_approve_main; } ;;
esac
