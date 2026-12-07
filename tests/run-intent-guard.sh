#!/bin/sh
# usage: run-intent-guard.sh <intent-guard.sh> <casesfile>   lines: block|prompt or allow|prompt
pass=0; fail=0
while IFS='|' read -r want prompt; do
  case "$want" in ''|\#*) continue ;; esac
  esc=$(printf '%s' "$prompt" | awk '{ gsub(/\\/, "\\\\"); gsub(/"/, "\\\""); printf "%s", $0 }')
  out=$(printf '{"session_id":"x","prompt":"%s"}' "$esc" | sh "$1" 2>&1)
  got=allow
  case "$out" in *'"block"'*) got=block ;; esac
  case "$out" in *"awk:"*|*"grep:"*|*"unexpected"*) got=ERR ;; esac
  if [ "$got" = "$want" ]; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL want=$want got=$got :: $prompt :: $(printf '%s' "$out" | cut -c1-200)"; fi
done < "$2"
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
