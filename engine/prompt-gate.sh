#!/bin/sh
# prompt-gate.sh — re-states the rules for THIS branch's issue type on every prompt.
#
# WHY THIS EXISTS AT ALL: the rules are in CLAUDE.md, which is loaded once per session. Over
# a long session a rule read at message 1 competes with forty messages of more recent
# instruction, and "just add a field quickly" is exactly the prompt that wins that
# competition. Re-injecting keeps it current rather than historical.
#
# WHY IT CARRIES STATE: an abstract reminder is easy to acknowledge and not act on. "Branch
# mainStable carries no story id" is a fact the agent has to answer for, recomputed fresh
# each prompt, so it is never stale.
#
# WHAT IT DOES NOT DO: it does not bind the developer. A developer typing code into their
# editor is doing their job. This governs what the AGENT may generate.

set -u
REPO="${CLAUDE_PROJECT_DIR:-$(pwd)}"
. "$(dirname "$0")/aidlc-config.sh"
aidlc_load "$REPO"

emit() {
  msg=$(printf '%s' "$1" | tr -d '"\\' | awk '{ if (NR>1) printf "\\n"; printf "%s", $0 }')
  printf '{"hookSpecificOutput":{"hookEventName":"UserPromptSubmit","additionalContext":"%s"}}\n' "$msg"
  exit 0
}

ROOT=""; DIR="$REPO"
while [ "$DIR" != "/" ] && [ -n "$DIR" ]; do
  [ -d "$DIR/$AIDLC_WORK_DIR" ] && { ROOT="$DIR"; break; }
  P=$(dirname "$DIR"); [ "$P" = "$DIR" ] && break; DIR="$P"
done
ROOT=$(aidlc_resolve_root "$ROOT")   # walk-up result, else aidlc.yaml planning_root
[ -z "$ROOT" ] && exit 0

# ---------------------------------------------------------------- the planning repo itself
# BA and QA clone only this repository and never write service code, so the whole
# code-generation rule set is noise to them -- and a hook that talks past its reader every
# single prompt is a hook people learn to ignore, which costs the prompts that do matter.
# This repo holds no service source, so there is nothing here for the gate to protect.
# Only a SEPARATE planning repo (the workspace layout) qualifies. A single repo keeps its stories
# AND its code, so it has work_dir too: it is recognised by its own aidlc.yaml, unless that file
# declares repo_role: planning.
if [ "$REPO" = "$ROOT" ] && { [ ! -f "$REPO/aidlc.yaml" ] || grep -q "^repo_role:[[:space:]]*planning" "$REPO/aidlc.yaml"; }; then
  emit "[planning repo] This is a planning workspace - requirements, stories, sprints and test
plans. There is no service code here, so the code-generation rules do not apply; they live in
the service repositories and bind the agent there.

What this repo owns: $AIDLC_PLANNING_DIR (PRD, backlog, architecture) and
$AIDLC_WORK_DIR/<ID>/ (story.md, bug.md, test-plan.md - the contract developers
build against). Work-item status lives in the tracker (Azure DevOps / Jira), not here.

Two things here are machine-read by the gates in the service repos, so keep their shape:
  - the heading ## 3. Acceptance criteria, followed later by ## 4.
  - each criterion as - **AC-1**: **Given** ... **When** ... **Then** ...
A story whose criteria are still the template <placeholder> form is rejected as unwritten.

Never link from here into a service repository - BA and QA do not have them checked out.
Reference service files as plain paths."
fi

HOOKDIR=$(dirname "$0")
[ -f "$HOOKDIR/issue-type.sh" ] && . "$HOOKDIR/issue-type.sh" || exit 0

BRANCH=$(git -C "$REPO" symbolic-ref --short HEAD 2>/dev/null || echo "")
ID=$(printf '%s' "$BRANCH" | grep -o -E -i "${AIDLC_ID_REGEX:-[A-Za-z]+-[0-9]+(-[0-9]+)*}" | head -1 | tr 'a-z' 'A-Z')
SRC="branch $BRANCH"
EXEMPT=""

read_override "$REPO"
case "$OVR_STATE" in
  id)     ID="$OVR_ID"; SRC=".aaid-story" ;;
  exempt) EXEMPT="$OVR_REASON (expires $OVR_EXPIRES)" ;;
esac
OVR_NOTE=$(override_note)

# Resolve the type only once the id is known: the id is authoritative (BUG-0001 is a bug
# on any branch) and the branch prefix is the fallback.
resolve_type "$BRANCH" "$ID"

# ---------------------------------------------------------------- where in the flow
# Works out what the developer should do next, so the agent can end its reply with one
# concrete command instead of leaving them to remember the sequence. Reads the WORKING TREE
# (so it sees hand edits too), not the agent's session log.
work_state() {
  CHANGED=$({ git -C "$REPO" diff --cached --name-only --diff-filter=ACM
              git -C "$REPO" diff --name-only --diff-filter=ACM
              git -C "$REPO" ls-files --others --exclude-standard; } 2>/dev/null | sort -u)
  SRCCHANGED=''; DOCGAP=''
  for f in $CHANGED; do
    case "$f" in docs/*|*/docs/*|*.md) continue ;; esac
    aidlc_is_source "$f" || continue
    SRCCHANGED=yes
    area=$(aidlc_feature_area "$f")
    [ -z "$area" ] && continue
    printf '%s\n' "$CHANGED" | grep -qx "$(aidlc_feature_doc "$area")" || DOCGAP=yes
  done
}

SUGGEST_ONE="End your reply with ONE short line in this form, and nothing more elaborate:
  Next: <command or action> - <six words on why>
Say it only if this turn actually moved the work forward. Skip it for a question,
a dead end, or a turn where nothing changed - a suggestion after no progress is noise."
SUGGEST=$SUGGEST_ONE
# sug <workflow...> : SUGGEST becomes the list of commands that can follow this turn - the
# step named above first, then the others that fit - kept to what this person's role runs.
NROLE=""
if [ "${AIDLC_ROLE_MODE:-off}" != off ]; then aidlc_role "$REPO"; NROLE=$AIDLC_ROLE; fi
sug() {
  aidlc_next_steps "$REPO" "${AIDLC_AGENT:-claude}" "$NROLE" "When this turn moved the work forward" "$@"
  SUGGEST=${AIDLC_NEXT:-$SUGGEST_ONE}
}

# ---------------------------------------------------------------- exemption
if [ -n "$EXEMPT" ]; then
  emit "[issue gate] EXEMPTION declared in .aaid-story: $EXEMPT
Code generation is permitted for this reason only. Anything broader still needs a description.

Next for the developer: finish the exempted work, then delete .aaid-story.
$SUGGEST"
fi

# ---------------------------------------------------------------- Epic
if [ "$CODE_ALLOWED" = no ]; then
  sug refine-backlog write-story
  emit "[issue gate] ISSUE TYPE: EPIC ($BRANCH). NO CODE on this branch.

An epic is a container, not a unit of work - its acceptance criteria live in its children,
so code written against it has none. If this prompt asks you to implement something, do not.
Help break the epic down instead: propose the child stories or tasks, each with its own
acceptance criteria, and offer to write them into
$ROOT/$AIDLC_WORK_DIR/<STORY-ID>/story.md

Next for the developer: the refine-backlog workflow to break this epic down, then start one child on its
own branch - feat/<STORY-ID>-<slug>.
$SUGGEST"
fi

# ---------------------------------------------------------------- Improvement
if [ "$NEEDS_DESC" = no ]; then
  work_state
  if [ -z "$SRCCHANGED" ]; then
    NEXT="Next for the developer: make the change. No description is needed for this type."
  elif [ -n "$DOCGAP" ]; then
    sug document-change review-code explain-change
    NEXT="Next for the developer: /document-change - the existing feature document has not
been brought up to date with the code it describes."
  else
    sug story-complete review-code create-pr
    NEXT="Next for the developer: /story-complete - code and documents have both moved."
  fi
  emit "[issue gate] ISSUE TYPE: IMPROVEMENT ($BRANCH). No description required up front.

Behaviour is meant to be unchanged, so there is nothing to specify in advance. Two rules
still apply: if you find yourself changing behaviour, stop - that is a Story or a Bug, not an
improvement, and it needs its own description. And the existing docs/features/<area>.md must
be brought up to date before the turn ends, because the code it describes has moved.

$NEXT
$SUGGEST"
fi

# ---------------------------------------------------------------- needs a description
KIND_FILE=$([ "$DESC_KIND" = bug ] && echo bug.md || echo story.md)
KIND_TPL=$([ "$DESC_KIND" = bug ] && echo bug-template.md || echo story-template.md)

RULE="If this prompt asks you to write or change service source code, do not write it yet.
Say the description is missing, then offer to draft it WITH the developer into
$ROOT/$AIDLC_WORK_DIR/<ID>/$KIND_FILE using
$ROOT/$AIDLC_TEMPLATES_DIR/$KIND_TPL
Drafting it for them is encouraged; skipping it is not.
This binds you, the agent. A developer editing code by hand is not subject to it.
Never create or edit .aaid-story yourself - an exemption is a person's decision.
$OVR_NOTE"

if [ -z "$ID" ]; then
  sug start-work
  emit "[issue gate] ISSUE TYPE: $TYPE ($SRC carries no work-item id).
$RULE

Next for the developer: /start-work to create the branch properly, or name it
<type>/<ID>-<slug> by hand.
$SUGGEST"
fi

DESC=$(desc_path "$ROOT" "$DESC_KIND" "$ID")

if [ ! -f "$DESC" ]; then
  if [ "$DESC_KIND" = bug ]; then sug raise-bug review-artifact; else sug write-story review-artifact; fi
  emit "[issue gate] ISSUE TYPE: $TYPE $ID - NO DESCRIPTION FILE.
Expected $DESC
$RULE

Next for the developer: write $DESC - offer to draft it with them in this turn, which is
usually faster than waiting for it.
$SUGGEST"
fi

# ---------------------------------------------------------------- the implementation plan
# Where the plan stands, restated every prompt: the agent must not start coding against a draft,
# and must not drift from an approved plan without saying so. Logic: plan-gate.sh.
PLAN_NOTE=""; PLAN_OK=yes
if [ -f "$HOOKDIR/plan-gate.sh" ]; then
  . "$HOOKDIR/plan-gate.sh"
  if plan_applies "$DESC_KIND"; then
    plan_status "$ROOT" "$ID"
    _pmode=""; [ "$AIDLC_PLAN_MODE" = enforce ] || _pmode="
(plan_gate: $AIDLC_PLAN_MODE - not refused yet, but plan first all the same.)"
    if [ "$PLAN_STATE" = approved ]; then
      PLAN_NOTE="[plan gate] Plan approved by $PLAN_BY ($PLAN_FP): $PLAN
Implement exactly this plan: the approach in section 3, only the files in section 4. Needing another
file or approach means updating the plan and asking the person to approve it again (approve plan) -
any change to the plan withdraws the approval."
    else
      PLAN_OK=no; plan_message "$ID"
      PLAN_NOTE="[plan gate] ${PLAN_MSG#Blocked by the plan gate: }$_pmode"
    fi
  fi
fi

# ---------------------------------------------------------------- Bug
if [ "$DESC_KIND" = bug ]; then
  work_state
  if [ -z "$SRCCHANGED" ]; then
    sug debug plan-change
    NEXT="Next for the developer: investigate. Record what you rule out in section 5 as you go.$([ "$PLAN_OK" = no ] && printf '\n%s' 'Once the root cause is proven, /plan-change for the fix - the person approves it before the fix is written.')"
  elif [ -n "$DOCGAP" ]; then
    sug document-change review-code explain-change
    NEXT="Next for the developer: /document-change, then write the RCA in section 6 of $DESC."
  else
    sug story-complete review-code create-pr
    NEXT="Next for the developer: /story-complete - confirm the RCA in section 6 is written."
  fi
  emit "[issue gate] ISSUE TYPE: BUG $ID.
Description: $DESC

Work the bug in this order: read the observed behaviour in section 2, reproduce it, then
investigate. Keep section 5 (investigation log) as you go, dead ends included - the next
person learns more from what you ruled out than from the answer.

Do not write the fix before you can say what the defect IS. A change that makes the symptom
disappear is not the same as a change that removes the cause.

Before the turn ends you owe section 6, the root cause analysis: what the root cause actually
was, why it was not caught, how long it was live, and what stops it recurring. A test that
fails without the fix is the minimum there.
${PLAN_NOTE:+
$PLAN_NOTE
}
$NEXT
$SUGGEST"
fi

# ---------------------------------------------------------------- Story / Task / Sub-Task
ACS=$(sed -n '/^##[[:space:]]*3[.]/,/^##[[:space:]]*4[.]/p' "$DESC" \
      | grep -E '^[[:space:]]*-[[:space:]]+[*][*]AC-[0-9]+[*][*]' \
      | grep -c -v -E '<[a-zA-Z ]+>' || true)
if [ "${ACS:-0}" -lt 1 ]; then
  sug write-story review-artifact
  emit "[issue gate] ISSUE TYPE: $TYPE $ID - section 3 has NO WRITTEN ACCEPTANCE CRITERIA.
Every bullet there is still the template placeholder form.
$RULE

Next for the developer: add criteria to section 3 of $DESC in the form
- **AC-1**: **Given** ... **When** ... **Then** ... - the gate counts exactly that shape.
$SUGGEST"
fi

work_state
if [ -z "$SRCCHANGED" ] && [ "$PLAN_OK" = no ]; then
  sug plan-change
  NEXT="Next for the developer: /plan-change - weigh the options, then approve the plan (approve plan)
before any code is written."
elif [ -z "$SRCCHANGED" ]; then
  sug implement
  NEXT="Next for the developer: implement the approved plan against those criteria. Nothing is changed yet."
elif [ -n "$DOCGAP" ]; then
  sug document-change review-code explain-change
  NEXT="Next for the developer: /document-change - feature source has changed and at least one
docs/features/<area>.md has not. Review the code, apply what you find, then document."
else
  sug story-complete review-code explain-change create-pr
  NEXT="Next for the developer: /story-complete - code and documents have both moved, so the
remaining step is to verify every criterion and fill in the record."
fi

emit "[issue gate] ISSUE TYPE: $TYPE $ID - OK, $ACS acceptance criteria.
Contract: $DESC
Write code only against those criteria. If this prompt asks for something outside them,
say which criterion it falls outside and get the description updated before building it.
When you change a feature, update docs/features/<area>.md in the same turn: what changed
in behaviour, what you tested, and what you did NOT verify.
${PLAN_NOTE:+
$PLAN_NOTE
}
$NEXT
$SUGGEST"
