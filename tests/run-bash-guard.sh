#!/bin/sh
# usage: run-bash-guard.sh <hookdir> <projdir> <casesfile> [dispatcher]
# Each case line: expect|command   (expect = allow | ask | deny; <NL> = newline; # = comment)
# With "dispatcher", every case goes through aidlc-hook.sh (claude pre-shell) instead of
# bash-guard.sh directly: proves the dispatcher's fast path never changes a decision.
HOOK="$1/bash-guard.sh"; export CLAUDE_PROJECT_DIR="$2"
[ "${4:-}" = dispatcher ] && HOOK="$1/aidlc-hook.sh"
jesc() { printf '%s' "$1" | awk 'BEGIN{RS="\001"} { gsub(/\\/,"\\\\"); gsub(/"/,"\\\""); gsub(/\n/,"\\n"); printf "%s", $0 }'; }
pass=0; fail=0
while IFS='|' read -r expect cmd; do
  case "$expect" in ''|\#*) continue ;; esac
  cmd=$(printf '%s' "$cmd" | sed "s|<WORKSPACE>|$(dirname "$2")|g; s|<PROJ>|$2|g" | sed 's/<NL>/\
/g')
  rm -rf "$2/.git/aidlc-dedupe" 2>/dev/null
  out=$(printf '{"session_id":"t","tool_name":"Bash","tool_input":{"command":"%s","description":"x"},"cwd":"%s"}' "$(jesc "$cmd")" "$(jesc "$2")" | sh "$HOOK" claude pre-shell 2>&1)
  got=allow
  case "$out" in *'"deny"'*) got=deny ;; *'"ask"'*) got=ask ;; esac
  # A hook that crashes prints shell diagnostics instead of JSON.
  case "$out" in '{'*|'') ;; *) got=ERR ;; esac
  if [ "$got" = "$expect" ]; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL want=$expect got=$got :: $cmd"; echo "     $(printf '%s' "$out" | cut -c1-260)"; fi
done < "$3"
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
