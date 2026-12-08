# adapter.sh (cursor) - answer a guardrail decision in Cursor's hook format.
# Permission hooks must always print valid JSON: Cursor blocks on malformed output. preToolUse
# does not enforce "ask", so a pre-edit ask becomes a deny; beforeShellExecution and
# beforeMCPExecution do ask. The prompt hook can block but cannot
# add context; the stop hook continues through followup_message.
aidlc_answer() {
  case "$EVENT" in
    pre-edit|pre-shell|pre-mcp)
      if [ -n "$DENY" ]; then printf '{"permission":"deny","user_message":"%s","agent_message":"%s"}\n' "$(E "$DENY")" "$(E "$DENY")"
      elif [ -n "$ASK" ]; then
        if [ "$EVENT" != pre-edit ]; then printf '{"permission":"ask","user_message":"%s","agent_message":"%s"}\n' "$(E "$ASK")" "$(E "$ASK")"
        else printf '{"permission":"deny","user_message":"%s","agent_message":"%s"}\n' "$(E "$ASK_AS_DENY")" "$(E "$ASK_AS_DENY")"; fi
      else printf '{"permission":"allow"}\n'; fi ;;
    prompt)
      if [ -n "$BLOCK" ]; then printf '{"continue":false,"user_message":"%s"}\n' "$(E "$BLOCK")"
      else printf '{"continue":true}\n'; fi ;;
    stop)
      if [ -n "$BLOCK" ]; then printf '{"followup_message":"%s"}\n' "$(E "$BLOCK")"; else printf '{}\n'; fi ;;
    *) printf '{}\n' ;;
  esac
}
