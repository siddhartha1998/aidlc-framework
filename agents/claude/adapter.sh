# adapter.sh (claude) - answer a guardrail decision in Claude Code's hook format.
# Sourced by aidlc-hook.sh. Inputs: DENY ASK BLOCK CTX SYS EVENT; E() escapes for JSON.
aidlc_answer() {
  if [ -n "$DENY" ]; then
    printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' "$(E "$DENY")"
  elif [ -n "$ASK" ]; then
    printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"%s"}}\n' "$(E "$ASK")"
  elif [ -n "$BLOCK" ]; then
    printf '{"decision":"block","reason":"%s"}\n' "$(E "$BLOCK")"
  elif [ -n "$CTX" ]; then
    _ev=UserPromptSubmit; [ "$EVENT" = post-edit ] && _ev=PostToolUse
    # A note for the person (e.g. "plan approved") travels with the agent's context.
    _sm=""; [ -n "$SYS" ] && _sm="\"systemMessage\":\"$(E "$SYS")\","
    printf '{%s"hookSpecificOutput":{"hookEventName":"%s","additionalContext":"%s"}}\n' "$_sm" "$_ev" "$(E "$CTX")"
  elif [ -n "$SYS" ]; then
    printf '{"systemMessage":"%s"}\n' "$(E "$SYS")"
  fi
}
