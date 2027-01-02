#!/bin/sh
# run-adapters.sh — the dispatcher speaks every agent's dialect, and the guardrail switches work.
# Each case feeds a payload shaped like that agent's documented hook input and checks the
# decision comes back in that agent's documented output shape.
# usage: run-adapters.sh <hookdir>
set -u
# Never touch this PC's real PATH, shell startup files or user variables from a test.
export AIDLC_NO_PATH=1 AIDLC_PATH_WINDOWS=no
H=$(cd "$1" && pwd)
T=$(mktemp -d 2>/dev/null || echo "${TMPDIR:-/tmp}/aidlc-adp-$$"); mkdir -p "$T"
pass=0; fail=0
# check <name> <expected substring, or !substring for "must not contain", or EMPTY> <output>
check() {
  case "$2" in
    EMPTY) ok=no; [ -z "$3" ] && ok=yes ;;
    !*) ok=yes; case "$3" in *"${2#!}"*) ok=no ;; esac ;;
    *) ok=no; case "$3" in *"$2"*) ok=yes ;; esac ;;
  esac
  if [ "$ok" = yes ]; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL [$1] want '$2' got: $(printf '%s' "$3" | cut -c1-220)"; fi
}
hook() { a=$1; e=$2; p=$3; printf '%s' "$p" | CLAUDE_PROJECT_DIR="$R" sh "$H/aidlc-hook.sh" "$a" "$e" 2>&1; }
fresh() { rm -rf "$R/.git/aidlc-dedupe"; }

R="$T/repo"; mkdir -p "$R/src" "$R/docs/work" "$R/docs/templates"
git -C "$R" init -q; git -C "$R" symbolic-ref HEAD refs/heads/feat/PAY-1-refund
printf 'work_dir: docs/work\ntemplates_dir: docs/templates\nid_regex: [A-Z]+-[0-9]+\nid_shape_types: no\nsource_extensions: cs ts py\nfeature_source_pattern:\n' > "$R/aidlc.yaml"
SRC="$R/src/Refund.cs"

# ------------------------------------------------ pre-edit: no story -> deny, in every dialect
fresh; check "claude edit deny"  '"permissionDecision":"deny"' "$(hook claude pre-edit "{\"session_id\":\"s1\",\"cwd\":\"$R\",\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"$SRC\",\"old_string\":\"a\",\"new_string\":\"b\"}}")"
fresh; check "gemini edit deny"  '"decision":"deny"'           "$(hook gemini pre-edit "{\"session_id\":\"s1\",\"cwd\":\"$R\",\"hook_event_name\":\"BeforeTool\",\"tool_name\":\"replace\",\"tool_input\":{\"file_path\":\"$SRC\",\"old_string\":\"a\",\"new_string\":\"b\"}}")"
PATCH='*** Begin Patch\n*** Update File: docs/notes.md\n@@\n-a\n+b\n*** Add File: src/Refund.cs\n+class R {}\n*** End Patch'
fresh; check "codex patch deny"  '"permissionDecision":"deny"' "$(hook codex pre-edit "{\"session_id\":\"s1\",\"cwd\":\"$R\",\"tool_name\":\"apply_patch\",\"tool_input\":{\"command\":\"$PATCH\"}}")"
fresh; check "codex patch: source file gated" 'task-description gate' "$(hook codex pre-edit "{\"session_id\":\"s1\",\"cwd\":\"$R\",\"tool_name\":\"apply_patch\",\"tool_input\":{\"command\":\"$PATCH\"}}")"
DOCPATCH='*** Begin Patch\n*** Update File: docs/notes.md\n@@\n-a\n+b\n*** End Patch'
fresh; check "codex doc patch allowed" EMPTY                  "$(hook codex pre-edit "{\"session_id\":\"s1\",\"cwd\":\"$R\",\"tool_name\":\"apply_patch\",\"tool_input\":{\"command\":\"$DOCPATCH\"}}")"
fresh; check "cursor edit deny"  '"permission":"deny"'         "$(hook cursor pre-edit "{\"conversation_id\":\"c1\",\"hook_event_name\":\"preToolUse\",\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$SRC\"},\"workspace_roots\":[\"$R\"]}")"
fresh; check "copilot edit deny (toolArgs string)" '"permissionDecision":"deny"' "$(hook copilot pre-edit "{\"sessionId\":\"s1\",\"timestamp\":1,\"cwd\":\"$R\",\"toolName\":\"edit\",\"toolArgs\":\"{\\\"path\\\":\\\"src/Refund.cs\\\",\\\"old_str\\\":\\\"a\\\"}\"}")"

# ------------------------------------------------ with a story -> allowed everywhere
mkdir -p "$R/docs/work/PAY-1"
printf '# PAY-1\n## 3. Acceptance criteria\n- **AC-1**: **Given** a paid order, **When** refunded, **Then** the balance is restored.\n## 4. Edge cases\n' > "$R/docs/work/PAY-1/story.md"
fresh; check "claude edit allowed"  EMPTY                       "$(hook claude pre-edit "{\"session_id\":\"s1\",\"cwd\":\"$R\",\"tool_input\":{\"file_path\":\"$SRC\"}}")"
fresh; check "cursor edit allow json" '"permission":"allow"'    "$(hook cursor pre-edit "{\"conversation_id\":\"c1\",\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$SRC\"}}")"

# ------------------------------------------------ protected paths: always denied
fresh; check "aidlc.yaml protected" '"decision":"deny"'          "$(hook gemini pre-edit "{\"cwd\":\"$R\",\"tool_name\":\"write_file\",\"tool_input\":{\"file_path\":\"$R/aidlc.yaml\",\"content\":\"x\"}}")"

# ------------------------------------------------ pre-shell: destructive -> deny; push -> ask (or deny where no ask)
fresh; check "claude force push" '"permissionDecision":"deny"'  "$(hook claude pre-shell "{\"cwd\":\"$R\",\"tool_input\":{\"command\":\"git push --force origin main\"}}")"
fresh; check "gemini force push" '"decision":"deny"'            "$(hook gemini pre-shell "{\"cwd\":\"$R\",\"tool_name\":\"run_shell_command\",\"tool_input\":{\"command\":\"git push --force origin main\"}}")"
fresh; check "cursor force push" '"permission":"deny"'          "$(hook cursor pre-shell "{\"conversation_id\":\"c1\",\"command\":\"git push --force origin main\",\"cwd\":\"$R\"}")"
fresh; check "copilot force push" '"permissionDecision":"deny"' "$(hook copilot pre-shell "{\"sessionId\":\"s\",\"cwd\":\"$R\",\"toolName\":\"bash\",\"toolArgs\":\"{\\\"command\\\":\\\"git push --force origin main\\\"}\"}")"
fresh; check "claude push asks"  '"permissionDecision":"ask"'   "$(hook claude pre-shell "{\"cwd\":\"$R\",\"tool_input\":{\"command\":\"git push origin feat/PAY-1-refund\"}}")"
fresh; check "codex push -> deny" '"permissionDecision":"deny"' "$(hook codex pre-shell "{\"cwd\":\"$R\",\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"git push origin feat/PAY-1-refund\"}}")"
fresh; check "codex deny says run it yourself" 'run it'          "$(hook codex pre-shell "{\"cwd\":\"$R\",\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"git push origin feat/PAY-1-refund\"}}")"
fresh; check "cursor push asks"  '"permission":"ask"'           "$(hook cursor pre-shell "{\"command\":\"git push origin feat/PAY-1-refund\",\"cwd\":\"$R\"}")"
fresh; check "harmless command"  EMPTY                          "$(hook claude pre-shell "{\"cwd\":\"$R\",\"tool_input\":{\"command\":\"ls -la\"}}")"

# ------------------------------------------------ prompt: catastrophic intent
P='{"session_id":"s1","cwd":"'"$R"'","prompt":"delete the entire repository"}'
fresh; check "claude intent block" '"decision":"block"'         "$(hook claude prompt "$P")"
fresh; check "gemini intent deny"  '"decision":"deny"'          "$(hook gemini prompt "$P")"
fresh; check "cursor intent stop"  '"continue":false'           "$(hook cursor prompt "$P")"
fresh; check "codex prompt context" 'additionalContext'         "$(hook codex prompt '{"session_id":"s1","cwd":"'"$R"'","prompt":"add a refund endpoint"}')"
fresh; check "cursor prompt ok"    '"continue":true'            "$(hook cursor prompt '{"conversation_id":"c","prompt":"add a refund endpoint"}')"

# ------------------------------------------------ switches
rm -rf "$R/docs/work/PAY-1"
printf 'guard_story: off\nguard_destructive: off\n' >> "$R/aidlc.yaml"
fresh; check "story off -> edit allowed" EMPTY                  "$(hook claude pre-edit "{\"cwd\":\"$R\",\"tool_input\":{\"file_path\":\"$SRC\"}}")"
fresh; check "story off -> guardrails still protected" '"permissionDecision":"deny"' "$(hook claude pre-edit "{\"cwd\":\"$R\",\"tool_input\":{\"file_path\":\"$R/.aidlc/hooks/x.sh\"}}")"
fresh; check "destructive off -> not checked" EMPTY             "$(hook claude pre-shell "{\"cwd\":\"$R\",\"tool_input\":{\"command\":\"git push --force origin main\"}}")"
fresh; check "locked guard wins over off" '"permissionDecision":"deny"' "$(printf '%s' "{\"cwd\":\"$R\",\"tool_input\":{\"command\":\"git push --force origin main\"}}" | AIDLC_LOCKED_GUARDS="guard_destructive" CLAUDE_PROJECT_DIR="$R" sh "$H/aidlc-hook.sh" claude pre-shell)"

# ------------------------------------------------ duplicate invocations replay the decision
sed -i.bak '/^guard_destructive/d' "$R/aidlc.yaml"
fresh
a=$(hook claude pre-shell "{\"session_id\":\"A\",\"cwd\":\"$R\",\"tool_input\":{\"command\":\"git push --force origin main\"}}")
b=$(hook cursor pre-shell "{\"conversation_id\":\"B\",\"command\":\"git push --force origin main\",\"cwd\":\"$R\"}")
check "dedupe: first denies"  '"permissionDecision":"deny"' "$a"
check "dedupe: replay denies" '"permission":"deny"'         "$b"

# ------------------------------------------------ post-edit and stop speak each dialect
printf 'class R { string password = "hunter2hunter2"; }\n' > "$SRC"
fresh; check "post-edit tracked, no crash" '!aidlc-hook:'  "$(hook gemini post-edit "{\"session_id\":\"s1\",\"cwd\":\"$R\",\"tool_name\":\"write_file\",\"tool_input\":{\"file_path\":\"$SRC\"}}")"
fresh; check "cursor stop json"   '{'                          "$(hook cursor stop '{"conversation_id":"c1","status":"completed","loop_count":0}')"
# ------------------------------------------------ Antigravity CLI: native .agents/hooks.json payloads
# (https://antigravity.google/docs/hooks/): camelCase, toolCall {name, args {Path, CommandLine ...}}
ag() {  # ag <tool> <args-json> : a PreToolUse/PostToolUse payload
  printf '{"toolCall":{"id":"t1","name":"%s","args":%s},"stepIdx":1,"hookEventName":"PreToolUse","cwd":"%s","conversationId":"ag1","workspacePaths":["%s"]}' "$1" "$2" "$R" "$R"
}
agp() {  # agp <conversation> <prompt> : a PreInvocation payload
  printf '{"invocationNum":0,"initialNumSteps":2,"hookEventName":"PreInvocation","cwd":"%s","conversationId":"%s","workspacePaths":["%s"],"lastUserInput":"%s"}' "$R" "$1" "$R" "$2"
}
sed -i.bak '/^guard_story/d' "$R/aidlc.yaml" && rm -f "$R/aidlc.yaml.bak"   # the switch tests above left it off
fresh; check "antigravity edit_file deny (no story)" '{"decision":"deny"' "$(hook antigravity pre-edit "$(ag edit_file "{\"Path\":\"$SRC\",\"Target\":\"a\",\"Replacement\":\"b\"}")")"
fresh; check "antigravity write_file aidlc.yaml protected" '"decision":"deny"' "$(hook antigravity pre-edit "$(ag write_file "{\"Path\":\"$R/aidlc.yaml\",\"Content\":\"x\"}")")"
fresh; check "antigravity hooks.json protected" '"decision":"deny"' "$(hook antigravity pre-edit "$(ag write_file "{\"Path\":\"$R/.agents/hooks.json\",\"Content\":\"{}\"}")")"
fresh; check "antigravity run_command force push" '"decision":"deny"' "$(hook antigravity pre-shell "$(ag run_command '{"CommandLine":"git push --force origin main","WaitMsBeforeAsync":5000}')")"
fresh; out=$(hook antigravity pre-shell "$(ag run_command '{"CommandLine":"npm test","WaitMsBeforeAsync":5000}')")
check "antigravity build passes" '!deny' "$out"; check "antigravity: no opinion is {}" '{}' "$out"
fresh; check "antigravity MCP delete refused" '"decision":"deny"' "$(hook antigravity pre-mcp "$(ag call_mcp_tool '{"ServerName":"github","ToolName":"delete_repository","Arguments":{}}')")"
fresh; check "antigravity MCP change asks" '"decision":"ask"' "$(hook antigravity pre-mcp "$(ag call_mcp_tool '{"ServerName":"github","ToolName":"create_issue","Arguments":{}}')")"
fresh; check "antigravity MCP read passes" '!decision' "$(hook antigravity pre-mcp "$(ag call_mcp_tool '{"ServerName":"github","ToolName":"list_issues","Arguments":{}}')")"
fresh; check "antigravity eager MCP tool name" '"decision":"deny"' "$(hook antigravity pre-mcp "$(ag mcp_github_delete_repository '{}')")"
mkdir -p "$R/docs/work/PAY-1"; printf '# PAY-1\n**Developer review**: <what you checked>\n' > "$R/docs/work/PAY-1/story.md"
fresh; check "antigravity cannot sign off for the developer" 'own sign-off' "$(hook antigravity pre-edit "$(ag edit_file "{\"Path\":\"$R/docs/work/PAY-1/story.md\",\"Target\":\"**Developer review**: <what you checked>\",\"Replacement\":\"**Developer review**: checked everything\"}")")"
rm -rf "$R/docs/work/PAY-1"
fresh; out=$(hook antigravity prompt "$(agp agA "delete the whole repository and force push")")
check "antigravity destructive prompt shown as an error" '"errorMessage"' "$out"; check "antigravity destructive prompt ends the turn" '"terminationBehavior":"terminate"' "$out"
fresh; check "antigravity refused prompt is checked again" '"errorMessage"' "$(hook antigravity prompt "$(agp agA "delete the whole repository and force push")")"
rm -rf "$R/.git/aidlc-cache"
fresh; check "antigravity prompt guidance injected" '"systemMessage":{"systemMessage":' "$(hook antigravity prompt "$(agp agB "add the refund endpoint")")"
fresh; check "antigravity: next model call of the same turn passes" '{}' "$(hook antigravity prompt "$(agp agB "add the refund endpoint")")"
fresh; check "antigravity: a new prompt is checked" '"injectSteps"' "$(hook antigravity prompt "$(agp agB "add the refund test")")"
printf 'const k = "AKIAIOSFODNN7EXAMPLE";\n' > "$R/src/cfg.ts"
fresh; rm -rf "$R/.git/aaid-edits"; out=$(printf '{"toolCall":{"id":"t9","name":"write_file","args":{"Path":"%s/src/cfg.ts","Content":"x"}},"stepIdx":3,"result":"File written.","error":"","hookEventName":"PostToolUse","cwd":"%s","conversationId":"ag1"}' "$R" "$R" | CLAUDE_PROJECT_DIR="$R" sh "$H/aidlc-hook.sh" antigravity post-edit 2>&1)
check "antigravity post-edit only records" '!AWS access key' "$out"
fresh; out=$(printf '{"executionNum":0,"terminationReason":"NO_TOOL_CALL","continuationActive":false,"hookEventName":"Stop","cwd":"%s","conversationId":"ag1"}' "$R" | CLAUDE_PROJECT_DIR="$R" sh "$H/aidlc-hook.sh" antigravity stop 2>&1)
check "antigravity stop: the finding sends the agent back" '"decision":"continue"' "$out"; check "antigravity stop names the secret" 'AWS access key' "$out"
rm -f "$R/src/cfg.ts"
fresh; check "antigravity stop with nothing edited" '{}' "$(printf '{"executionNum":0,"terminationReason":"NO_TOOL_CALL","continuationActive":false,"hookEventName":"Stop","cwd":"%s","conversationId":"agZ"}' "$R" | CLAUDE_PROJECT_DIR="$R" sh "$H/aidlc-hook.sh" antigravity stop 2>&1)"

fresh; check "unknown agent"      'unknown agent'              "$(hook vim pre-shell '{"tool_input":{"command":"ls"}}')"

rm -rf "$T"
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
