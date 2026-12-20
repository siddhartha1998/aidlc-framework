# adapter.sh (antigravity) - answer a guardrail decision in Antigravity CLI's native hook format
# (workspace .agents/hooks.json; https://antigravity.google/docs/hooks/). Antigravity replaced
# Gemini CLI on 2026-06-18.
#   PreToolUse    {"decision":"deny"|"ask","reason":...}; {} lets the call through
#   PreInvocation (our prompt event) adds guidance as an injected system message; a refused prompt
#                 shows the person an error and ends the turn before the model is called
#   PostToolUse   a finding is appended to the tool result the agent reads (overwriteResult)
#   Stop          {"decision":"continue","reason":...} sends the agent back with the reason
# Antigravity fails OPEN on a crash, a timeout or bad JSON, so every branch prints valid JSON.
aidlc_answer() {
  case "$EVENT" in
    pre-edit|pre-shell|pre-mcp)
      if [ -n "$DENY" ]; then printf '{"decision":"deny","reason":"%s"}\n' "$(E "$DENY")"
      elif [ -n "$ASK" ]; then printf '{"decision":"ask","reason":"%s"}\n' "$(E "$ASK")"
      else printf '{}\n'; fi ;;
    prompt)
      if [ -n "$BLOCK" ]; then
        printf '{"injectSteps":[{"errorMessage":{"userMessage":"%s"}}],"terminationBehavior":"terminate"}\n' "$(E "$BLOCK")"
      elif [ -n "$CTX" ]; then
        printf '{"injectSteps":[{"systemMessage":{"systemMessage":"%s","metadata":{"source":"aidlc"}}}]}\n' "$(E "$CTX")"
      else printf '{}\n'; fi ;;
    post-edit)
      _m=""; for _p in "$BLOCK" "$DENY" "$CTX"; do [ -n "$_p" ] && _m="$_m${_m:+

}$_p"; done; [ -n "$_m" ] || _m=$SYS
      if [ -n "$_m" ]; then printf '{"overwriteResult":"%s"}\n' "$(E "${RESULT:-}${RESULT:+

}$_m")"
      else printf '{}\n'; fi ;;
    stop)
      if [ -n "$BLOCK" ]; then printf '{"decision":"continue","reason":"%s"}\n' "$(E "$BLOCK")"; else printf '{}\n'; fi ;;
    *) printf '{}\n' ;;
  esac
}
