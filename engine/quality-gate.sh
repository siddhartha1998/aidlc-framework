#!/bin/sh
# quality-gate.sh — Stop hook: fixed point 2. Before the agent may end a turn, every file it
# edited this session must pass the CODE STANDARD and the SECURITY STANDARD.
#
#   code standard     code-standard.sh --files                        (per stack: stacks/*.conf - same as pre-commit / CI)
#   security standard security-check.sh --files                       (same rules as every other point)
#
# WHY AT THE END OF THE TURN, NOT AFTER EVERY EDIT: formatting a half-written change is noise,
# and a formatter can cost ~10s a run. The end of the turn is the last moment the agent still
# holds the context to fix what it wrote; at commit time the developer would have to.
# Security runs here too, once for all the files of the turn: a scan after every edit cost seconds
# per file. With guard_quality off and guard_security_edit on, the dispatcher sets
# AIDLC_SECURITY_ONLY=1 and only the security standard is checked.
#
# Only the AGENT's edits are checked (the session log written by track-edit.sh). A developer's
# hand edits are checked at commit and in CI, never here.
#
# Only files changed since the last clean pass are re-checked, so a long session does not pay
# for its first edit on every turn.
#
# Loop safety: if the agent was already sent back once (stop_hook_active), failures are shown
# to the developer as a warning instead of blocking again -- pre-commit and CI still enforce.

set -u
PAYLOAD=$(cat)
REPO="${CLAUDE_PROJECT_DIR:-$(pwd)}"
HOOKDIR=$(cd "$(dirname "$0")" && pwd)

SID=$(printf '%s' "$PAYLOAD" | grep -o '"session_id"[[:space:]]*:[[:space:]]*"[^"]*"' | head -1 \
      | sed 's/.*:[[:space:]]*"//; s/"$//')
[ -n "$SID" ] || SID=nosession
EDITS=${AIDLC_EDITS_DIR:-$REPO/.git/aaid-edits}
LOG="$EDITS/$SID.txt"
[ -f "$LOG" ] || exit 0
MARK="$EDITS/$SID.checked"
REENTRY=no
printf '%s' "$PAYLOAD" | grep -q '"stop_hook_active"[[:space:]]*:[[:space:]]*true' && REENTRY=yes

# Files the agent edited that still exist and changed since the last clean pass.
FILES=$(sort -u "$LOG" | while IFS= read -r f; do
  [ -f "$f" ] || continue
  if [ -f "$MARK" ] && [ ! "$f" -nt "$MARK" ]; then continue; fi
  printf '%s\n' "$f"
done)
[ -n "$FILES" ] || exit 0

OUT=""; FAIL=no
add() { OUT="$OUT
$1"; }

# ---------------------------------------------------------------- security standard
. "$HOOKDIR/aidlc-config.sh"; aidlc_load "$REPO"
if SEC=$(printf '%s\n' "$FILES" | tr '\n' '\0' | xargs -0 sh "$HOOKDIR/security-check.sh" --files 2>&1); then :
elif [ "$AIDLC_SECURITY_MODE" = enforce ]; then FAIL=yes; SEC="$SEC
For a secret: remove it, read it from configuration (environment, vault) and tell the developer the
value must be ROTATED - it has been on disk and in this session."
else SEC="$SEC
(security_mode: warn in aidlc.yaml - reported, not blocking. Pre-commit and CI still enforce.)"; fi
[ -n "$SEC" ] && add "$SEC"

# ---------------------------------------------------------------- code standard
# Per language, from the stack confs (code-standard.sh) - the same checks pre-commit and CI run.
# Grouped by repository: an agent session in a planning workspace can touch several repos.
svc_root() {  # nearest ancestor holding .git
  d=$(dirname "$1")
  while [ -n "$d" ] && [ "$d" != "/" ] && [ "$d" != "." ]; do
    [ -e "$d/.git" ] && { printf '%s' "$d"; return; }
    p=$(dirname "$d"); [ "$p" = "$d" ] && break; d="$p"
  done
}
[ "${AIDLC_SECURITY_ONLY:-0}" = 1 ] && ROOTS="" || ROOTS=$(printf '%s\n' "$FILES" | while IFS= read -r f; do svc_root "$f"; echo; done | sort -u | grep -v '^$')

OIFS=$IFS; NL='
'
IFS=$NL
for R in $ROOTS; do IFS=$OIFS
  mine=$(printf '%s\n' "$FILES" | while IFS= read -r f; do case "$f" in "$R"/*) printf '%s\n' "${f#"$R"/}" ;; esac; done)
  [ -n "$mine" ] || continue
  res=$(cd "$R" && printf '%s\n' "$mine" | tr '\n' '\0' | xargs -0 sh "$HOOKDIR/code-standard.sh" --files 2>&1); rc=$?
  if [ $rc -ne 0 ]; then
    FAIL=yes
    add "Code standard ($R):
$(printf '%s\n' "$res" | grep -v '^code-standard: ')"
  fi
done; IFS=$OIFS

esc() { printf '%s' "$1" | tr '\\' '/' | tr -d '"' | awk '{ if (NR>1) printf "\\n"; printf "%s", $0 }'; }

if [ "$FAIL" = no ]; then
  touch "$MARK" 2>/dev/null
  # Warnings only: let the turn end, but put them in front of the agent's reply.
  if printf '%s' "$OUT" | grep -q '\[WARN\]'; then
    printf '{"systemMessage":"%s"}\n' "$(esc "[quality gate] Passed with warnings:$OUT")"
  fi
  exit 0
fi

if [ "$REENTRY" = yes ]; then
  printf '{"systemMessage":"%s"}\n' "$(esc "[quality gate] STILL FAILING after one attempt to fix - developer attention needed. Pre-commit and CI will block this until it is resolved.$OUT")"
  exit 0
fi

printf '{"decision":"block","reason":"%s"}\n' "$(esc "[quality gate - fixed point 2, end of turn] The files you edited do not yet meet the code and security standards.
$OUT

Fix these now, re-run the check that failed, and only then finish the turn. Do not weaken a
rule or add aidlc-allow to get past it unless the finding is genuinely a false positive - and if
so, say so explicitly in your reply so the reviewer can judge.")"
exit 0
