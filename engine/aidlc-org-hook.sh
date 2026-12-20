#!/bin/sh
# aidlc-org-hook.sh <agent> <event> — the hook an ORG-WIDE (machine-level) agent config calls.
#
# Platform deploys one hook config per agent to every developer machine (aidlc policy). That
# config runs in EVERY project, so this launcher decides what to do:
#   - the project registers its own AIDLC hooks for this agent (aidlc.yaml lists the agent and the
#     engine is vendored) -> step aside: the project's hooks run, and the machine policy file
#     (/etc/imark-aidlc/policy.yaml) still locks the guardrails there. No check runs twice.
#   - otherwise -> run the guardrails here: the project's vendored engine if it has one, else the
#     framework copy installed on the machine. A project that never ran aidlc init still gets
#     the destructive-command guard, the intent guard, protected files and the security check.
# Built-ins only on the step-aside path: it runs on every tool call.

AGENT=${1:-claude}; EVENT=${2:-}
case "$0" in */*) SELF=${0%/*} ;; *) SELF=. ;; esac

d=${CLAUDE_PROJECT_DIR:-${CURSOR_PROJECT_DIR:-${GEMINI_PROJECT_DIR:-$(pwd)}}}
case "$d" in *\\*) d=$(printf '%s' "$d" | tr '\\' '/') ;; esac
top=""
while [ -n "$d" ]; do
  if [ -d "$d/.git" ] || [ -f "$d/.git" ]; then top=$d; break; fi
  p=${d%/*}; [ "$p" = "$d" ] && break; d=$p
done

if [ -n "$top" ] && [ -f "$top/.aidlc/hooks/aidlc-hook.sh" ] && [ -f "$top/aidlc.yaml" ]; then
  registered=no
  while IFS= read -r l || [ -n "$l" ]; do
    case "$l" in *[[:cntrl:]]) l=${l%?} ;; esac
    case "$l" in agents:*) case " ${l#agents:} " in *" $AGENT "*) registered=yes ;; esac ;; esac
  done < "$top/aidlc.yaml"
  if [ "$registered" = yes ]; then
    cat >/dev/null                                                   # drain the payload; allow
    [ "$AGENT" = cursor ] && case "$EVENT" in pre-*) printf '{"permission":"allow"}\n' ;; prompt) printf '{"continue":true}\n' ;; *) printf '{}\n' ;; esac
    [ "$AGENT" = antigravity ] && printf '{}\n'     # its "no opinion"; empty output is logged as a failure
    exit 0
  fi
  exec sh "$top/.aidlc/hooks/aidlc-hook.sh" "$AGENT" "$EVENT"
fi
exec sh "$SELF/aidlc-hook.sh" "$AGENT" "$EVENT"
