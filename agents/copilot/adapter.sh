# adapter.sh (copilot) - answer a guardrail decision in GitHub Copilot's hook format.
# preToolUse supports allow/deny/ask (the cloud agent turns ask into deny); postToolUse can add
# context; agentStop continues with decision: block.
aidlc_answer() {
  if [ -n "$DENY" ]; then   printf '{"permissionDecision":"deny","permissionDecisionReason":"%s"}\n' "$(E "$DENY")"
  elif [ -n "$ASK" ]; then  printf '{"permissionDecision":"ask","permissionDecisionReason":"%s"}\n' "$(E "$ASK")"
  elif [ -n "$BLOCK" ]; then
    if [ "$EVENT" = stop ]; then printf '{"decision":"block","reason":"%s"}\n' "$(E "$BLOCK")"
    else printf '{"additionalContext":"%s"}\n' "$(E "$BLOCK")"; fi
  elif [ -n "$CTX" ]; then  printf '{"additionalContext":"%s"}\n' "$(E "$CTX")"
  fi
}
