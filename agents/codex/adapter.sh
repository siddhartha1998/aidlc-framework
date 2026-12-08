# adapter.sh (codex) - answer a guardrail decision in OpenAI Codex's hook format.
# Claude-compatible shapes, except that PreToolUse has no "ask": an ask becomes a deny that tells
# the person to run the action themselves (an approval the agent can grant itself is no approval).
aidlc_answer() {
  if [ -n "$DENY" ]; then
    printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' "$(E "$DENY")"
  elif [ -n "$ASK" ] && [ "$EVENT" = pre-mcp ]; then :   # MCP change: Codex's own tool approval asks the person
  elif [ -n "$ASK" ]; then
    printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' "$(E "$ASK_AS_DENY")"
  elif [ -n "$BLOCK" ]; then
    printf '{"decision":"block","reason":"%s"}\n' "$(E "$BLOCK")"
  elif [ -n "$CTX" ]; then
    _ev=UserPromptSubmit; [ "$EVENT" = post-edit ] && _ev=PostToolUse
    printf '{"hookSpecificOutput":{"hookEventName":"%s","additionalContext":"%s"}}\n' "$_ev" "$(E "$CTX")"
  elif [ -n "$SYS" ]; then
    printf '{"systemMessage":"%s"}\n' "$(E "$SYS")"
  fi
}
