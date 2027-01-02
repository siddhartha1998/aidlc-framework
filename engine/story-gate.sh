#!/bin/sh
# story-gate.sh — the task-description gate, enforced at the moment code is written.
#
# Refuses Edit/Write/MultiEdit on source files unless the work has whatever its ISSUE TYPE
# requires. The type comes from the branch prefix; see issue-type.sh for the map.
#
#   Epic         no code at all -- break it into stories or tasks first
#   Story/Task   a story.md with acceptance criteria in section 3
#   Sub-Task     same
#   Bug          a bug.md describing the symptom (not criteria -- see issue-type.sh)
#   Improvement  nothing up front; the document is owed afterwards instead
#
# WHY A HOOK AND NOT A CONVENTION: the gate's whole value is that it binds before the code
# exists. A rule in CLAUDE.md is advice the model may weigh against the user's immediate
# request; a PreToolUse hook returning "deny" is not negotiable.
#
# WHO MAY OPEN THE GATE: anyone. The developer may write the description themselves. The
# gate asserts one EXISTS, never that the BA authored it -- a gate only a BA could open
# would make the BA a queue, and a blocked developer routes around the process entirely.
#
# No jq, no node: a backend developer has neither guaranteed. Pure POSIX sh + grep/sed.

set -u

PAYLOAD=""   # built-ins only: this runs before every code edit
while IFS= read -r _l || [ -n "$_l" ]; do PAYLOAD="$PAYLOAD$_l"; done

# First "file_path" only. In the hook payload file_path is the first key of tool_input, so
# content inside old_string/new_string can never shadow it -- the first match wins. Reading up to
# the next quote is safe because a Windows path escapes as \\, never \".
FILE=""; _r=$PAYLOAD
while :; do
  case "$_r" in *'"file_path"'*) _r=${_r#*'"file_path"'} ;; *) break ;; esac
  _t=${_r#"${_r%%[![:space:]]*}"}
  case "$_t" in :*) _t=${_t#:}; _t=${_t#"${_t%%[![:space:]]*}"} ;; *) continue ;; esac
  case "$_t" in '"'*'"'*) _t=${_t#?}; FILE=${_t%%'"'*}; break ;; esac
done
case "$FILE" in *\\*|*//*) FILE=$(printf '%s' "$FILE" | tr '\\' '/' | tr -s '/') ;; esac

# Per-project settings (source extensions, story location, gate mode) from the nearest aidlc.yaml.
case "$0" in */*) HOOKDIR=${0%/*} ;; *) HOOKDIR=. ;; esac
. "$HOOKDIR/aidlc-config.sh"
aidlc_up "$FILE"; FILEDIR=$UP
aidlc_load "$FILEDIR"

allow() { exit 0; }

# Process refusals honour aidlc.yaml gate_mode (observe | warn | enforce), so an existing
# project can adopt the gate gradually. Guardrail-file protection does not: it is always enforced.
deny() { aidlc_process_deny "$1"; }

hard_deny() {
  # The message is authored here, so it is kept free of double quotes and backslashes
  # (every path in it was normalised to forward slashes). JSON escaping then reduces to
  # newline -> \n, which awk does exactly. tr -d is the belt-and-braces guard: a stray
  # quote would otherwise produce malformed JSON and the hook would fail open, silently.
  aidlc_audit "deny-protected: $FILE"
  msg=$(printf '%s' "$1" | tr -d '"\\' | awk '{ if (NR>1) printf "\\n"; printf "%s", $0 }')
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' "$msg"
  exit 0
}

# ---------------------------------------------------------------- protected: the guardrails
# The agent may not edit the things that constrain the agent: its hooks and settings, the
# commit hooks, the CI pipeline, and the exemption file. A guardrail the guarded party can
# switch off is advice. These used to be explicitly ALLOWED here, which meant one Edit could
# disable every gate in this directory. A person edits them by hand and gets them reviewed;
# CODEOWNERS on these paths makes that review mandatory.
case "$FILE" in
  */.git/*|*/.claude/*|*/.agents/*|*/.githooks/*|*/.aaid-story|*/azure-pipelines*.yml|*/CODEOWNERS|*/.gitattributes|*/.aidlc/*|*/aidlc.yaml|*/.gemini/settings.json|*/.codex/*|*/.cursor/hooks.json|*/.mcp.json|*/.cursor/mcp.json|*/.vscode/mcp.json|*/.github/mcp.json|*/.github/hooks/*|*/.github/workflows/*|*/.gitlab-ci.yml|*/imark-aidlc/policy.yaml)
    hard_deny "Blocked: $FILE is a guardrail file, and the agent may not change its own guardrails.

Protected: every agent hook config (.claude/, .gemini/settings.json, .codex/, .cursor/hooks.json, MCP server configs (.mcp.json, .cursor/mcp.json),
.github/hooks/), agent skills (.agents/), CI files (.github/workflows/, .gitlab-ci.yml), .git/ (its config holds your role), .githooks/, azure-pipelines*.yml, CODEOWNERS,
.gitattributes, aidlc.yaml and .aidlc/ (this project's guardrail settings), and .aaid-story.

If this change is genuinely needed, tell the developer exactly what to change and why, and let
them make it by hand. It goes through review like any other change to the process." ;;
esac
aidlc_is_protected_extra "$FILE" && hard_deny "Blocked: $FILE is protected by this project's aidlc.yaml (protected_paths).
Tell the developer what to change and why; a person makes the change and it goes through review."

# guard_story: off in aidlc.yaml -> this script guards the protected paths above and nothing else.
[ "${AIDLC_SKIP_STORY:-0}" = 1 ] && allow

# ---------------------------------------------------------------- scope
# Only production and test source counts. Docs, planning files and editor dotfiles are always
# writable -- blocking those would stop a developer from writing the very description that
# opens the gate.
case "$FILE" in
  "") allow ;;                                   # no path extracted: fail open, nothing else can tell
  */docs/*|*.md|*.txt) allow ;;
  */.vscode/*|*/.idea/*) allow ;;
  */"${AIDLC_WORK_DIR%%/*}"/*|*/aaid_artifacts/*|*/.aaid/*) allow ;;
esac
# Source, by this project's definition (aidlc.yaml source_extensions). Anything else is not.
aidlc_is_source "$FILE" || allow

# ---------------------------------------------------------------- locate the planning repo
DIR=$FILEDIR
ROOT=""
while [ "$DIR" != "/" ] && [ "$DIR" != "." ] && [ -n "$DIR" ]; do
  if [ -d "$DIR/$AIDLC_WORK_DIR" ]; then ROOT="$DIR"; break; fi
  aidlc_up "$DIR"; PARENT=$UP
  [ "$PARENT" = "$DIR" ] && break
  DIR="$PARENT"
done

# A developer without the planning repo cannot be gated by it. Say nothing rather than
# blocking: an unexplained refusal teaches people to disable the hook.
[ -n "$ROOT" ] || ROOT=$AIDLC_PLANNING_ROOT   # walk-up result, else aidlc.yaml planning_root
[ -z "$ROOT" ] && allow

SERVICE_ROOT=$FILEDIR
while [ "$SERVICE_ROOT" != "/" ] && [ -n "$SERVICE_ROOT" ]; do
  [ -d "$SERVICE_ROOT/.git" ] && break
  aidlc_up "$SERVICE_ROOT"; PARENT=$UP
  [ "$PARENT" = "$SERVICE_ROOT" ] && break
  SERVICE_ROOT="$PARENT"
done

# ---------------------------------------------------------------- issue type
[ -f "$HOOKDIR/issue-type.sh" ] && . "$HOOKDIR/issue-type.sh" || allow

aidlc_branch "$SERVICE_ROOT"
aidlc_id_in "$BRANCH"; STORY=$ID
SRC="branch '$BRANCH'"

# A declared exception (build fix, hotfix, spike) stands the gate down -- but only a dated,
# unexpired one, written by a person. See read_override in issue-type.sh.
read_override "$SERVICE_ROOT"
case "$OVR_STATE" in
  id)     STORY="$OVR_ID"; SRC=".aaid-story" ;;
  exempt) exit 0 ;;
esac
OVR_NOTE=""; [ "$OVR_STATE" = none ] || OVR_NOTE=$(override_note)

# Resolve the type only once the id is known: the id is authoritative (BUG-0001 is a bug
# on any branch) and the branch prefix is the fallback. Resolving earlier would answer
# from the weaker signal.
resolve_type "$BRANCH" "$STORY"

# ---------------------------------------------------------------- Epic: never code
if [ "$CODE_ALLOWED" = no ]; then
  deny "Blocked: this is an EPIC branch ($BRANCH).

An epic is a container, not a unit of work. Its acceptance criteria live in its children, so
code written directly against it has none by construction - which is the thing this gate exists
to prevent.

Break it down first:
  1. Run the refine-backlog workflow, or write the child stories by hand into
     $ROOT/$AIDLC_WORK_DIR/<STORY-ID>/story.md
  2. Start one of them on its own branch: feat/<STORY-ID>-<slug>

$TYPE_HELP"
fi

# ---------------------------------------------------------------- Improvement: no description
if [ "$NEEDS_DESC" = no ]; then
  # Nothing is owed up front. The Stop hook still requires the existing document to be
  # brought up to date, because the code it describes has changed.
  exit 0
fi

# The checks below run in order and the first that fails answers: work-item id, description,
# acceptance criteria, ready gate, and last the plan gate.
howto() { HOWTO="How to proceed:
  1. Write the description:  $ROOT/$AIDLC_WORK_DIR/<ID>/$([ "$DESC_KIND" = bug ] && echo bug.md || echo story.md)
     Template:               $ROOT/$AIDLC_TEMPLATES_DIR/$([ "$DESC_KIND" = bug ] && echo bug-template.md || echo story-template.md)
     You may write it yourself -- it does not have to come from the BA.
  2. Name the branch:        <type>/<ID>-<slug>
  3. For a build fix, hotfix or spike, a PERSON (not the agent) writes the reason on line 1 of
     $SERVICE_ROOT/.aaid-story and an expiry on line 2:  expires: YYYY-MM-DD
$OVR_NOTE

$TYPE_HELP"; }

if [ -z "$STORY" ]; then
  howto
  deny "Blocked by the task-description gate: this branch names no work item.

Branch '$BRANCH' resolves to issue type $TYPE, which needs a description, but carries no id.

$HOWTO"
fi

DESC=$(desc_path "$ROOT" "$DESC_KIND" "$STORY")

if [ ! -f "$DESC" ]; then
  howto
  deny "Blocked by the task-description gate: no description for $STORY (type $TYPE).

Expected: $DESC
Resolved $STORY from $SRC.

$HOWTO"
fi

# ---------------------------------------------------------------- plan gate (plan_gate)
# The description says WHAT; the implementation plan says HOW, and the person approved it before a
# line of it was written. Only then, and only in the files it lists. Logic: plan-gate.sh.
plan_check() {
  [ -f "$HOOKDIR/plan-gate.sh" ] || exit 0
  . "$HOOKDIR/plan-gate.sh"
  plan_applies "$DESC_KIND" || exit 0
  # QA's test code is not the developer's change: QA writes tests from the acceptance criteria or a
  # bug's reproduction steps at any time, before or after the plan, and the plan does not list them.
  # A developer's code AND unit tests are the change itself: they wait for the approved plan, so the
  # developer sees what the agent will do before it does it. No role chosen counts as dev.
  aidlc_role_kind "$FILE" "$SERVICE_ROOT"
  if [ "$AIDLC_KIND" = test ]; then aidlc_role "$SERVICE_ROOT"; [ "$AIDLC_ROLE" = qa ] && exit 0; fi
  plan_status "$ROOT" "$STORY"
  if [ "$PLAN_STATE" != approved ]; then
    plan_message "$STORY"
    aidlc_process_deny "$PLAN_MSG" "$AIDLC_PLAN_MODE"
  fi
  plan_covers "$PLAN" "$FILE" "$SERVICE_ROOT" "$ROOT" && exit 0
  aidlc_process_deny "Blocked by the plan gate: ${FILE#"$SERVICE_ROOT"/} is not in the approved plan for $STORY.
Section 4 of $PLAN lists the files this change may touch, and the person approved that list.

If the file is genuinely needed: stop, add it to section 4 with the reason, tell the person what
changed in the plan and why, and ask them to approve it again:  approve plan" "$AIDLC_PLAN_MODE"
}

# ---------------------------------------------------------------- content requirements
if [ "$DESC_KIND" = bug ]; then
  # A bug owes a SYMPTOM, not criteria. Section 2 of the bug template is the observed
  # behaviour: what happens, where, and how to reproduce it. Without that the investigation
  # has no subject and the RCA afterwards has nothing to be the root cause OF.
  # An unedited template satisfies a presence check while describing nothing. Prose
  # heuristics kept getting this wrong (the template's bare 1. 2. 3. reproduction markers
  # read as content), so compare against the template itself: identical once whitespace is
  # removed means nobody has written in this section yet. Exact, and it cannot drift as the
  # template is reworded.
  BUGTPL="$ROOT/$AIDLC_TEMPLATES_DIR/bug-template.md"
  sec2() { sed -n '/^##[[:space:]]*2[.]/,/^##[[:space:]]*3[.]/p' "$1" | sed '1d' | tr -d '[:space:]'; }
  HAVE=$(sec2 "$DESC")
  SAME=no
  [ -f "$BUGTPL" ] && [ "$HAVE" = "$(sec2 "$BUGTPL")" ] && SAME=yes
  LETTERS=$(printf '%s' "$HAVE" | tr -cd 'A-Za-z' | wc -c | tr -d ' ')
  if [ "$SAME" = yes ] || [ "${LETTERS:-0}" -lt 20 ]; then
    deny "Blocked: bug $STORY has no symptom described.

$DESC exists, but section 2 (Observed behaviour) is empty.
An investigation with no written symptom cannot be shown to have fixed anything, and the RCA
you owe afterwards would have nothing to be the root cause of.

Fill in what happens, where, and the steps to reproduce it. Then investigate."
  fi
  plan_check
fi

# ---------------------------------------------------------------- Research: the question
# A spike with no written question is how a day disappears. The thing it owes up front is not
# criteria -- it is what would count as an answer, and what decision the answer unblocks.
if [ "$DESC_KIND" = research ]; then
  RESTPL="$ROOT/$AIDLC_TEMPLATES_DIR/research-template.md"
  sec2r() { sed -n '/^##[[:space:]]*2[.]/,/^##[[:space:]]*3[.]/p' "$1" | sed '1d' | tr -d '[:space:]'; }
  HAVE=$(sec2r "$DESC")
  LETTERS=$(printf '%s' "$HAVE" | tr -cd 'A-Za-z' | wc -c | tr -d ' ')
  if { [ -f "$RESTPL" ] && [ "$HAVE" = "$(sec2r "$RESTPL")" ]; } || [ "${LETTERS:-0}" -lt 20 ]; then
    deny "Blocked: research $STORY has no question written.

$DESC exists, but section 2 (The question) is empty or still the template.
A spike with no written question has no finish line, and the findings it produces afterwards
have nothing to be findings ABOUT.

Write what you are trying to learn, what would count as an answer, and which decision the
answer unblocks. Then investigate."
  fi
  exit 0
fi

# Story / Task / Sub-Task: acceptance criteria.
# A description that exists but says nothing is the failure mode this gate is really for:
# it satisfies a presence check while leaving the code unspecified.
# The -v filter drops the template's own example criteria. A story whose section 3 is still
# <state>/<action>/<observable outcome> has been copied, not written, and constrains nothing.
# One pass over the story: "<criteria count> <readiness>" (the ready gate below uses the second).
_st=$(awk '
  !rs && match($0, /[*][*]Readiness[*][*][ \t]*[|][ \t]*`?/) {
    rs = 1; r = substr($0, RSTART + RLENGTH); match(r, /^[A-Za-z_-]*/); r = tolower(substr(r, 1, RLENGTH)) }
  /^##[ \t]*3[.]/, /^##[ \t]*4[.]/ { if (/^[ \t]*-[ \t]+[*][*]AC-[0-9]+[*][*]/ && !/<[a-zA-Z ]+>/) n++ }
  END { print n + 0, r }' "$DESC")
ACS=${_st%% *}; READY=${_st#* }; ACS=${ACS:-0}

if [ "$ACS" -lt 1 ]; then
  deny "Blocked by the task-description gate: $STORY has no acceptance criteria.

$DESC exists, but section '3. Acceptance criteria' contains no AC bullets.
A description without criteria does not constrain the code - which is the whole point.

Add at least one, in the template's form:
  - **AC-1**: **Given** <context>, **When** <action>, **Then** <outcome>."
fi

# ---------------------------------------------------------------- ready gate (ready_gate: on)
# Criteria that exist are not yet criteria anyone has checked. With the ready gate on, code waits
# for the story's Readiness row to say `ready` - which /review-artifact sets only on a READY
# verdict. Off by default: a project switches it on in aidlc.yaml once its BAs review stories.
if [ "${AIDLC_READY_GATE:-off}" = on ]; then
  if [ "$READY" != ready ]; then
    deny "Blocked by the ready gate: story $STORY is not reviewed as READY (Readiness: ${READY:-not set}).

$DESC has acceptance criteria, but nobody has checked them yet. This project codes only against
stories that passed review (aidlc.yaml ready_gate: on).

How to proceed:
  1. Run the review-artifact workflow on the story: it writes the review and, on a READY verdict,
     sets the story's Readiness row to ready.
  2. Fix any BLOCKER or MAJOR findings first; READY_WITH_FIXES is not ready.
  3. For a build fix, hotfix or spike, a PERSON writes a dated .aaid-story exemption (see above)."
  fi
fi

plan_check
