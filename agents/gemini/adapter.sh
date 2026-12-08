# adapter.sh (gemini) - answer a guardrail decision in Gemini CLI's hook format.
# Gemini has no "ask": an ask becomes a deny telling the person to run it themselves. On
# AfterTool a deny replaces the tool result with the finding; on AfterAgent it sends the reason
# back as a correction prompt.
aidlc_answer() {
  if [ -n "$DENY" ]; then    printf '{"decision":"deny","reason":"%s"}\n' "$(E "$DENY")"
  elif [ -n "$ASK" ] && [ "$EVENT" = pre-mcp ]; then :   # MCP change: Gemini's own confirmation (server not trusted) asks the person
  elif [ -n "$ASK" ]; then   printf '{"decision":"deny","reason":"%s"}\n' "$(E "$ASK_AS_DENY")"
  elif [ -n "$BLOCK" ]; then printf '{"decision":"deny","reason":"%s"}\n' "$(E "$BLOCK")"
  elif [ -n "$CTX" ]; then   printf '{"hookSpecificOutput":{"additionalContext":"%s"}}\n' "$(E "$CTX")"
  elif [ -n "$SYS" ]; then   printf '{"systemMessage":"%s"}\n' "$(E "$SYS")"
  fi
}
