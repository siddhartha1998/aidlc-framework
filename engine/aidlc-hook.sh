#!/bin/sh
# aidlc-hook.sh <agent> <event> — the ONE entry point every AI coding agent calls.
#
#   agent: claude | antigravity | codex | cursor | copilot | gemini (legacy Gemini CLI)
#   event: prompt | pre-edit | pre-shell | pre-mcp | post-edit | stop
#
# It translates the agent's hook payload into the canonical (Claude-Code-shaped) JSON the
# guardrail scripts were built and tested against, runs the guardrails this project switched on
# in aidlc.yaml, combines their answers, and translates the decision back into what that agent
# understands. The guardrails themselves never learn which agent called them.
#
# Design and the full mapping tables: docs/ARCHITECTURE.md, section 3.
# POSIX sh + awk + git. No jq, node or python: a hook must run on a bare developer machine.

set -u
AGENT=${1:-claude}; EVENT=${2:-}
export AIDLC_AGENT="$AGENT"   # prompt-gate.sh writes the next commands the way this agent runs them
case "$0" in */*) HOOKDIR=${0%/*} ;; *) HOOKDIR=. ;; esac
. "$HOOKDIR/aidlc-config.sh"

# Process start-up is the whole cost of a hook (30-400 ms each on Windows, depending on the
# machine's antivirus), so the payload is read in ONE awk pass and everything after it uses
# shell built-ins. Add a process to this file only with a reason.

# ---------------------------------------------------------------- JSON helpers (for script output)
# jf <key> <json> : the first STRING value of "key", unescaped.
jf() {
  printf '%s' "$2" | awk -v key="\"$1\"" '
    BEGIN { RS = "\001" }
    {
      s = $0
      while ((p = index(s, key)) > 0) {
        s = substr(s, p + length(key))
        if (match(s, /^[ \t\r\n]*:[ \t\r\n]*"/)) { s = substr(s, RLENGTH + 1); found = 1; break }
      }
      if (!found) exit
      out = ""; n = length(s)
      for (i = 1; i <= n; i++) {
        c = substr(s, i, 1)
        if (c == "\"") break
        if (c == "\\") {
          i++; d = substr(s, i, 1)
          if (d == "n") out = out "\n"; else if (d == "t") out = out "\t"; else if (d == "r") out = out ""
          else if (d == "u") { out = out "?"; i += 4 } else out = out d
        } else out = out c
      }
      printf "%s", out
    }'
}
# esc <text> : JSON string body (backslash, quote, control characters).
esc() { printf '%s' "$1" | awk 'BEGIN { RS = "\001" } { gsub(/\\/, "\\\\"); gsub(/"/, "\\\""); gsub(/\t/, "\\t"); gsub(/\r/, ""); gsub(/\n/, "\\n"); printf "%s", $0 }'; }

# ---------------------------------------------------------------- normalise the payload (one awk)
# Sets SESSION CWD PROMPT COMMAND TOOL FILES STOP_ACTIVE, their JSON-escaped E_* twins, NOW and
# KEY (the dedupe hash). awk reads the payload straight from stdin. Copilot sends tool arguments as a JSON *string* (toolArgs), which is
# decoded and searched first; Codex edits arrive as one apply_patch naming every file.
eval "$(awk -v ev="$EVENT" '
  function getv(s, key,   p, found, out, n, i, c, d) {
    key = "\"" key "\""; found = 0
    while ((p = index(s, key)) > 0) {
      s = substr(s, p + length(key))
      if (match(s, /^[ \t\r\n]*:[ \t\r\n]*"/)) { s = substr(s, RLENGTH + 1); found = 1; break }
    }
    if (!found) return ""
    out = ""; n = length(s)
    for (i = 1; i <= n; i++) {
      c = substr(s, i, 1)
      if (c == "\"") break
      if (c == "\\") { i++; d = substr(s, i, 1)
        if (d == "n") out = out "\n"; else if (d == "t") out = out "\t"; else if (d == "r") out = out ""
        else if (d == "u") { out = out "?"; i += 4 } else out = out d
      } else out = out c
    }
    return out
  }
  function first(s, keys,   k, n, i, v) { n = split(keys, k, " "); for (i = 1; i <= n; i++) { v = getv(s, k[i]); if (v != "") return v } return "" }
  function sq(v) { gsub(/\047/, "\047\\\047\047", v); return "\047" v "\047" }
  function je(v) { gsub(/\\/, "\\\\", v); gsub(/"/, "\\\"", v); gsub(/\t/, "\\t", v); gsub(/\r/, "", v); gsub(/\n/, "\\n", v); return v }
  function hash(s,   h, i) { h = 5381; for (i = 1; i <= length(s); i++) h = (h * 33 + index(" !#$%&()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[]^_`abcdefghijklmnopqrstuvwxyz{|}~", substr(s, i, 1))) % 2147483647; return h }
  function has(set, w) { return w != "" && index(set, " " w " ") > 0 }
  # codeask(prompt) : 1 = the person asks for a change to code. Only then does the prompt hook look
  # at the story, its criteria, the plan and the role. It reads the first change verb and what
  # follows it: "add a refund endpoint" is code, "write a story for the refund endpoint" is not, a
  # question or a greeting is not. A wrong guess loses only a reminder: the gates themselves run on
  # the edit (pre-edit, pre-shell), whatever the prompt said.
  function codeask(p,   n, w, i, j, verb, strong, doc, code, noun, polite, ask) {
    verb = " implement develop refactor add build change convert create delete enhance extend fix generate improve integrate make migrate modify optimise optimize patch port remove rename replace resolve rewrite scaffold update write "
    strong = " implement develop refactor "
    code = " class code component controller endpoint function method module service test tests "
    doc = " acceptance adr adrs architecture backlog board branch brd bug bugs changelog comment comments commit criteria criterion design diagram doc docs document documentation documents email epic epics issue item letter list memory message note notes plan plans pr prd presentation readme release report requirement requirements review roadmap sprint standup stories story subtask summary table task tasks template ticket tickets "
    noun = " a an any each last latest my no our run that the their this which your "
    polite = " also and can could hello hey hi i just kindly lets like need now ok okay please to want we would you "
    ask = " are describe did do does explain find how is list read review search show summarise summarize tell was what whats when where which who why "
    p = tolower(p); gsub(/[^a-z0-9]+/, " ", p); sub(/^ /, "", p); n = split(p, w, " ")
    i = 1; while (i <= n && has(polite, w[i])) i++
    if (i <= n && has(ask, w[i])) return 0
    if (w[i] == "code") return 1
    for (; i <= n; i++) {
      if (!has(verb, w[i]) || (i > 1 && has(noun, w[i-1]))) continue
      if (has(strong, w[i])) return 1
      for (j = i + 1; j <= n && j <= i + 6; j++) {
        if (has(code, w[j]) && !has(doc, w[j+1])) return 1
        if (has(doc, w[j]) || (w[j] ~ /^(pull|merge)$/ && w[j+1] ~ /^requests?$/)) {
          if (w[j] ~ /^(bugs?|issue)$/ && w[i] ~ /^(fix|resolve|patch)$/) return 1
          # a document first; code as well only when it is asked for next ("... and implement it")
          for (j++; j <= n; j++) if (has(strong, w[j]) && (w[j-1] == "and" || w[j-1] == "then")) return 1
          return 0
        }
      }
      return 1
    }
    return 0
  }
  BEGIN { RS = "\001" }
  {
    raw = $0; src = raw
    # Antigravity: {"toolCall": {"name": ..., "args": {"Path", "Content", "CommandLine" ...}}}
    a = getv(raw, "toolArgs"); if (a ~ /^[ \t\r\n]*\{/) src = a; else if ((p = index(raw, "\"toolCall\"")) > 0) src = substr(raw, p)
    session = first(raw, "session_id sessionId conversation_id conversationId")
    cwd = getv(raw, "cwd"); gsub(/\\/, "/", cwd)
    prompt = getv(raw, "prompt"); if (prompt == "" && ev == "prompt") prompt = getv(raw, "lastUserInput")
    command = first(src, "command CommandLine")
    tool = first(raw, "tool_name toolName"); if (tool == "" && src != raw && index(raw, "\"toolCall\"")) tool = getv(src, "name")
    if (tool == "call_mcp_tool") tool = "mcp_" getv(src, "ServerName") "_" getv(src, "ToolName")
    stop = (raw ~ /"stop_hook_active"[ \t]*:[ \t]*true/ || raw ~ /"continuationActive"[ \t]*:[ \t]*true/ || raw ~ /"loop_count"[ \t]*:[ \t]*[1-9]/) ? "true" : "false"
    files = ""
    if (ev == "pre-edit" || ev == "post-edit") {
      if (tool == "apply_patch" || command ~ /^\*\*\* Begin Patch/) {
        n = split(command, L, "\n")
        for (i = 1; i <= n; i++) if (L[i] ~ /^\*\*\* (Add File|Update File|Delete File|Move to): /) {
          f = L[i]; sub(/^\*\*\* [A-Za-z ]+: /, "", f); sub(/\r$/, "", f); files = files (files == "" ? "" : "\n") f }
        command = ""
      } else files = first(src, "file_path filePath path absolute_path target_file Path")
      gsub(/\\/, "/", files)
    }
    # The sign-off of the developer (story/bug Implementation record) and the approval of an
    # implementation plan belong to the person, never to the agent: SIGNL = each filled-in
    # "Developer review" / "Reviewed by" / "Plan approved by" / "Plan fingerprint" line this edit
    # WRITES that its old text did not already hold (an edit around an existing one passes).
    # (No apostrophes in this awk program: it is single-quoted.)
    signl = ""
    if (ev == "pre-edit" && raw ~ /Developer review|Reviewed by|Plan approved by|Plan fingerprint/) {
      nt = ""; ot = ""
      if (tool == "apply_patch" || getv(src, "command") ~ /^\*\*\* Begin Patch/) {
        n = split(getv(src, "command"), L, "\n")
        for (i = 1; i <= n; i++) { if (L[i] ~ /^\+/) nt = nt "\n" substr(L[i], 2); else if (L[i] ~ /^-/) ot = ot "\n" substr(L[i], 2) }
      } else {
        # every edit of a multi-edit: each "new_string" / "old_string" in turn
        s = src; while ((p = index(s, "\"new_string\"")) > 0) { nt = nt "\n" getv(s, "new_string"); s = substr(s, p + 12) }
        s = src; while ((p = index(s, "\"old_string\"")) > 0) { ot = ot "\n" getv(s, "old_string"); s = substr(s, p + 12) }
        nt = nt "\n" first(src, "content newString new_str file_text Content Replacement")
        ot = ot "\n" first(src, "oldString old_str Target")
      }
      n = split(nt, L, "\n")
      for (i = 1; i <= n; i++) {
        l = L[i]; sub(/\r$/, "", l)
        if (l ~ /\*\*(Developer review|Reviewed by|Plan approved by|Plan fingerprint)\*\*:[ \t]*[^ \t<]/ && index(ot, l) == 0) signl = signl (signl == "" ? "" : "\n") l
      }
    }
    print "SIGNL=" sq(signl)
    # Fast-path signals. RISKY: the command touches something the destructive guard cares about
    # (the same word list as the fast path inside bash-guard.sh); everything else - builds, tests, ls,
    # cat, grep - is answered without starting another process. DESTR: the prompt contains a
    # deleting verb, the only prompts the intent guard can refuse.
    lc = tolower(command)
    risky = (lc ~ /(^|[^a-z])(rm|rd|rmdir|del|erase|ri|remove-item|find|git|aidlc|aidlc\.cmd|tee|sed|cp|mv|copy|move|ren|rename-item|move-item|copy-item|set-content|add-content|out-file|new-item|ni|sc|ac|install|ln|truncate|dd|touch|chmod|python3?|py|node|perl|ruby|mkfs[.a-z0-9]*|format|format-volume|diskpart|clear-disk|initialize-disk|remove-partition|shutdown|stop-computer|restart-computer|terraform|helm|kubectl|az|gh|glab|sqlcmd|psql|mysql|sqlite3|invoke-sqlcmd|osql|curl|wget|invoke-webrequest|iwr|invoke-restmethod|irm|https?|powershell|pwsh|bash|sh|cmd)([^a-z]|$)/ || lc ~ />/) ? 1 : 0
    # Build tools only matter for the sub-commands bash-guard.sh acts on: dotnet ef / new,
    # (p)npm/yarn publish, ng / npx generate. dotnet build, npm test, ng serve stay fast.
    if (lc ~ /(^|[^a-z])dotnet[ \t]+(ef|new)([^a-z]|$)/ || lc ~ /(^|[^a-z])(npm|pnpm|yarn)[ \t]+(un)?publish/ || lc ~ /(^|[^a-z])(ng|npx)[ \t].*(generate|[ \t]g[ \t])/) risky = 1
    # One read-only command on its own (no ; & | < > ` $( chaining) is safe whatever its verb.
    if (risky && lc !~ /[;&|<>`]|\$\(/) {
      if (lc ~ /^[ \t]*git[ \t]+(status|diff|log|show|blame|rev-parse|ls-files|ls-tree|describe|shortlog|grep|fetch|cat-file|reflog|whatchanged|config[ \t]+--get|branch[ \t]*$|branch[ \t]+(-a|-r|-v|-vv|--list|--show-current))([ \t]|$)/) risky = 0
      else if (lc ~ /^[ \t]*find[ \t]/ && lc !~ /-(delete|exec|execdir|ok|okdir|fprint)/) risky = 0
      else if (lc ~ /^[ \t]*sed[ \t]/ && lc !~ /(^|[ \t])(-i|--in-place)/) risky = 0
    }
    # MCP tool calls (tracker and repository servers): decided by the verb in the tool name.
    # Claude/Codex send mcp__server__tool, Gemini mcp_server_tool, Cursor the bare tool name.
    if (ev == "pre-mcp") {
      t = tolower(tool); sub(/^mcp:/, "", t)
      if (t ~ /^mcp__/) { sub(/^mcp__/, "", t); sub(/^.*__/, "", t) } else if (t ~ /^mcp_/) sub(/^mcp_[^_]*_/, "", t)
      w = "_" t "_"; gsub(/[^a-z0-9]+/, "_", w)
      if (w ~ /_(delete|remove|destroy|purge|drop|wipe)_/) mcpv = "deny"
      else if (w ~ /_(create|update|add|edit|set|merge|push|run|queue|trigger|close|reopen|approve|assign|link|unlink|comment|reply|post|put|patch|write|upload|move|transfer|fork|archive|lock|unlock|resolve|complete|abandon|vote|publish|rerun|cancel|retry|enable|disable|rename|import|execute|invoke|send|start|stop|restore|revert|label|tag|batch|mark|request|dismiss|submit)_/) mcpv = "ask"
      else if (w ~ /_(get|list|search|read|show|query|find|view|download|fetch|describe|count|me)_/) mcpv = "allow"
      else mcpv = "ask"
      print "MCPV=" mcpv
    }
    destr = (tolower(prompt) ~ /(delete|remove|wipe|erase|destroy|nuke|purge|trash|get rid of|blow away|clear out|clean out|drop|rm -|reset|force|truncate|format)/) ? 1 : 0
    print "RISKY=" risky; print "DESTR=" destr
    if (ev == "prompt") {
      print "CODEP=" codeask(prompt)
      lp = tolower(prompt); sub(/^[ \t\r\n]+/, "", lp)
      print "APPR=" ((lp ~ /^(approve (the )?plan|plan approved|\/approve-plan)/) ? 1 : 0)
    }
    srand(); now = srand()
    ks = (ev == "stop") ? session : ""
    print "SESSION=" sq(session); print "CWD=" sq(cwd); print "PROMPT=" sq(prompt)
    print "COMMAND=" sq(command); print "TOOL=" sq(tool); print "FILES=" sq(files); print "STOP_ACTIVE=" stop
    print "E_SESSION=" sq(je(session)); print "E_CWD=" sq(je(cwd)); print "E_PROMPT=" sq(je(prompt)); print "E_COMMAND=" sq(je(command))
    print "NOW=" now; print "KEY=" hash(ev "|" ks "|" files "|" command "|" prompt "|" stop "|" signl)
    if (ev == "post-edit") print "RESULT=" sq(getv(raw, "result"))
    if (ev == "prompt") print "TURN=" hash(session "|" prompt)
  }')"

PROJECT=${CLAUDE_PROJECT_DIR:-${CURSOR_PROJECT_DIR:-${GEMINI_PROJECT_DIR:-}}}
[ -n "$PROJECT" ] || PROJECT=$(cd "${CWD:-.}" 2>/dev/null && git rev-parse --show-toplevel 2>/dev/null || pwd)   # Codex, Copilot
case "$PROJECT" in *\\*) PROJECT=$(printf '%s' "$PROJECT" | tr '\\' '/') ;; esac
[ -n "$CWD" ] || { CWD="$PROJECT"; E_CWD=$(esc "$CWD"); }
export CLAUDE_PROJECT_DIR="$PROJECT"       # the guardrail scripts read this name

abspath() {  # abspath <path> : anchored at the hook's cwd when relative (sets AP, no subshell)
  case "$1" in /*|[A-Za-z]:/*) AP=$1 ;; "") AP="" ;; *) AP="$CWD/$1" ;; esac
}
# Canonical event names are Claude Code's, never the bare words "prompt"/"command": the scripts
# find fields by searching for "key", and a VALUE spelled like a key would be found first.
case "$EVENT" in prompt) EVN=UserPromptSubmit ;; pre-*) EVN=PreToolUse ;; post-edit) EVN=PostToolUse ;; stop) EVN=Stop ;; *) EVN=Unknown ;; esac

DENY=""; ASK=""; CTX=""; BLOCK=""; SYS=""
if [ -d "$PROJECT/.git" ]; then GITDIR="$PROJECT/.git"
else GITDIR=$(git -C "$PROJECT" rev-parse --absolute-git-dir 2>/dev/null || echo ""); fi
SID=${SESSION:-nosession}
EDITS="$GITDIR/aaid-edits"

prompt_workflow() {  # WFN: the workflow the prompt runs (/name, /aidlc:name, "run the name workflow"), or ""
  _w=$PROMPT; WFN=""
  while :; do case "$_w" in [[:space:]]*) _w=${_w#?} ;; *) break ;; esac; done
  case "$_w" in
    /*) WFN=${_w#/}; WFN=${WFN%%[[:space:]]*}; WFN=${WFN#aidlc:} ;;
    *[Rr]"un the "*[Ww]orkflow*) WFN=$(printf '%s' "$_w" | sed -n 's/.*[Rr]un the \([A-Za-z0-9-]*\) workflow.*/\1/p' | head -1) ;;
  esac
  case "$WFN" in *[!A-Za-z0-9-]*) WFN="" ;; esac
  [ -n "$WFN" ] && [ -f "$PROJECT/.aidlc/workflows/$WFN.md" ] || WFN=""
}

log_edits() {  # the session's edit log: the stop gates read it
  [ -d "$EDITS" ] || mkdir -p "$EDITS" 2>/dev/null
  set -f; _ifs=$IFS; IFS='
'
  for f in $FILES; do abspath "$f"; printf '%s\n' "$AP" >> "$EDITS/$SID.txt" 2>/dev/null; done
  IFS=$_ifs; set +f
  [ -f "$EDITS/$SID.stopok" ] && rm -f "$EDITS/$SID.stopok"   # the next stop must check again
  return 0
}

# ---------------------------------------------------------------- fast paths: nothing to check
# Most hook calls concern nothing a guardrail looks at. They are answered here, before the
# configuration is read or any guardrail process is started.
FAST=""
case "$EVENT" in
  pre-shell) [ "$RISKY" = 1 ] || FAST=1 ;;                       # build, test, ls, cat, grep ...
  pre-mcp)   [ "${MCPV:-ask}" = allow ] && FAST=1 ;;             # get / list / search tools
  post-edit) # Record the edit (built-ins). The files are checked together when the turn ends (stop).
             # Without a git repository there is nowhere to record it: scan now (dispatch).
             [ -n "$GITDIR" ] && { log_edits; FAST=1; } ;;
  prompt)    # Each prompt check has its own case: a code change (story, criteria, plan, role), a
             # workflow (role, next steps), "approve plan", a deleting verb (intent guard). A
             # greeting, a question or a document concerns none of them.
             prompt_workflow
             case "$WFN" in
               "") ;;
               implement|plan-change|debug|fix-build) CODEP=1 ;;   # the workflows that lead to code
               *) CODEP=0 ;;
             esac
             [ "${CODEP:-0}${APPR:-0}${DESTR:-0}$WFN" = 000 ] && FAST=1 ;;
  stop)      # Nothing edited this session, or nothing since the last clean stop.
             if [ ! -f "$EDITS/$SID.txt" ]; then FAST=1
             elif [ -f "$EDITS/$SID.stopok" ]; then FAST=1; fi ;;   # removed by every new edit
esac

# Antigravity has no per-prompt hook event in a workspace hooks.json: its prompt hook runs before
# EVERY model call of a turn (PreInvocation). Only the first call of a new user prompt does the
# prompt work; the other calls of that turn pass at once. A refused prompt is not recorded, so
# asking it again is checked again.
_tf=""
if [ "$AGENT" = antigravity ] && [ "$EVENT" = prompt ] && [ -n "$GITDIR" ]; then
  _tf="$GITDIR/aidlc-cache/agy-turn-$SID"; _lt=""
  [ -f "$_tf" ] && read -r _lt < "$_tf"
  if [ "$_lt" = "${TURN:-}" ]; then FAST=1
  else mkdir -p "$GITDIR/aidlc-cache" 2>/dev/null; echo "${TURN:-}" > "$_tf"; fi
fi

if [ -z "$FAST" ]; then
aidlc_load "$CWD"
aidlc_export      # the guardrail scripts started below reuse this parse instead of repeating it
fi

# ---------------------------------------------------------------- run guardrails, combine answers
append() { eval "_cur=\$$1"; if [ -n "$_cur" ]; then eval "$1=\"\$_cur

\$2\""; else eval "$1=\"\$2\""; fi; }
collect() {  # collect <script output>
  _o=$1; [ -n "$_o" ] || return 0
  case "$_o" in
    *'"permissionDecision":"deny"'*) [ -n "$DENY" ] || DENY=$(jf permissionDecisionReason "$_o") ;;
    *'"permissionDecision":"ask"'*)  [ -n "$ASK" ]  || ASK=$(jf permissionDecisionReason "$_o") ;;
  esac
  case "$_o" in *'"additionalContext"'*) append CTX "$(jf additionalContext "$_o")" ;; esac
  case "$_o" in *'"decision":"block"'*)  append BLOCK "$(jf reason "$_o")" ;; esac
  case "$_o" in *'"systemMessage"'*)     append SYS "$(jf systemMessage "$_o")" ;; esac
}
run() {  # run <script> <payload>   (here-document: no extra process for the payload)
  [ -f "$HOOKDIR/$1" ] || return 0
  collect "$(sh "$HOOKDIR/$1" 2>/dev/null <<AIDLC_PAYLOAD
$2
AIDLC_PAYLOAD
)"
}
canon_for() {  # canon_for <file-or-empty> -> CANON (built by assignment: no subshell)
  case "$1" in *\"*) _f="" ;; *) _f=$1 ;; esac      # a quote in a path is not a path
  CANON="{\"session_id\":\"$E_SESSION\",\"cwd\":\"$E_CWD\",\"hook_event_name\":\"$EVN\",\"tool_input\":{\"file_path\":\"$_f\",\"command\":\"$E_COMMAND\"},\"stop_hook_active\":$STOP_ACTIVE,\"prompt\":\"$E_PROMPT\"}"
}

# Story gate in "protected paths only" mode when the project switched guard_story off: the agent
# still may not edit its own guardrails. bash-guard calls story-gate for shell writes and
# inherits the same mode through the environment.
if aidlc_guard_on guard_story; then AIDLC_SKIP_STORY=0; else AIDLC_SKIP_STORY=1; fi
export AIDLC_SKIP_STORY

NL='
'
# Built-in classifiers (no process): the same protected list story-gate.sh enforces, the
# project's source extensions, and the config-like files a secret can hide in.
is_protected() {
  case "$1" in
    */.git/*|*/.claude/*|*/.agents/*|*/.githooks/*|*/.aaid-story|*/azure-pipelines*.yml|*/CODEOWNERS|*/.gitattributes|*/.aidlc/*|*/aidlc.yaml|*/.gemini/settings.json|*/.codex/*|*/.cursor/hooks.json|*/.mcp.json|*/.cursor/mcp.json|*/.vscode/mcp.json|*/.github/mcp.json|*/.github/hooks/*|*/.github/workflows/*|*/.gitlab-ci.yml|*/imark-aidlc/policy.yaml) return 0 ;;
  esac
  aidlc_is_protected_extra "$1"
}
file_ext() { _b=${1##*/}; case "$_b" in *.*) EXTN=${_b##*.} ;; *) EXTN="" ;; esac
  case "$EXTN" in *[A-Z]*) EXTN=$(printf '%s' "$EXTN" | tr 'A-Z' 'a-z') ;; esac; }
is_source() { file_ext "$1"; [ -n "$EXTN" ] && case " $AIDLC_SOURCE_EXT " in *" $EXTN "*) return 0 ;; esac; return 1; }
is_scannable() {   # source, or a file a credential is typically pasted into
  is_source "$1" && return 0
  case "$EXTN" in json|yaml|yml|xml|properties|env|config|ini|toml|conf|cfg|sh|ps1|psm1|bat|cmd|tf|tfvars|sql|pem|key|pfx|npmrc|pypirc) return 0 ;; esac
  case "${1##*/}" in .env*|*.env|Dockerfile|docker-compose*|.npmrc|.pypirc) return 0 ;; esac
  return 1
}

# The prompt reminder depends only on the branch, its story and the session's edits, so it is
# reused until one of them changes (or 10 minutes pass) instead of recomputed on every prompt.
prompt_context() {
  C="$GITDIR/aidlc-cache/prompt-$SID"
  if [ -n "$GITDIR" ] && [ -f "$C" ]; then
    _ok=1; T0=0; [ -f "$C.t" ] && read -r T0 < "$C.t"
    [ $((NOW - ${T0:-0})) -lt 600 ] || _ok=0
    [ "$GITDIR/HEAD" -nt "$C" ] && _ok=0
    [ -f "$GITDIR/config" ] && [ "$GITDIR/config" -nt "$C" ] && _ok=0   # the role changed: so do the next steps
    [ -f "$EDITS/$SID.txt" ] && [ "$EDITS/$SID.txt" -nt "$C" ] && _ok=0
    W="${AIDLC_PLANNING_ROOT:-$PROJECT}/$AIDLC_WORK_DIR"
    if [ $_ok = 1 ] && [ -d "$W" ]; then
      [ "$W" -nt "$C" ] && _ok=0
      for _s in "$W"/*/*.md "$PROJECT/.aaid-story"; do [ -f "$_s" ] && [ "$_s" -nt "$C" ] && { _ok=0; break; }; done
    fi
    if [ $_ok = 1 ]; then . "$C"; return 0; fi
  fi
  _before=$CTX; CTX=""
  run prompt-gate.sh "$CANON"
  if [ -n "$GITDIR" ]; then
    mkdir -p "$GITDIR/aidlc-cache" 2>/dev/null && { sqesc CTX; printf "CTX='%s'\n" "$SQ" > "$C"; echo "$NOW" > "$C.t"; }
  fi
  [ -n "$_before" ] && CTX="$_before

$CTX"
  return 0
}

# ---- roles: what this person may have the agent change (aidlc.yaml role_mode; aidlc join)
role_refuse() {  # role_refuse : DENY (enforce) or ASK (warn) with the role message
  aidlc_role_msg
  if [ "$AIDLC_ROLE_MODE" = enforce ]; then DENY=$AIDLC_ROLE_MSG; aidlc_audit "deny-role: $AIDLC_ROLE: $AIDLC_ROLE_WHY"
  else ASK="[aidlc warn mode - roles are being adopted; approve to proceed]
$AIDLC_ROLE_MSG"; fi
}
role_prompt() {  # the workflow named in the prompt must be one this role runs
  aidlc_role "$PROJECT"; aidlc_role_scope
  append CTX "[aidlc role] Your role on this PC: $AIDLC_ROLE_SCOPE.${AIDLC_ROLE_NOTE:+ $AIDLC_ROLE_NOTE}"
  [ -n "$WFN" ] || return 0; _n=$WFN
  aidlc_wf_field "$PROJECT/.aidlc/workflows/$_n.md" role; _lab=$_v
  aidlc_role_cmd_allows "$AIDLC_ROLE" "$_lab" && return 0
  _m="[aidlc role] $_n is a workflow for the $([ "$_lab" = arch ] && echo architect || echo "$_lab") role, and your role on this PC is $AIDLC_ROLE. Ask someone in that role to run it, or, if you hold it, choose it: aidlc role <role>.${AIDLC_ROLE_NOTE:+
$AIDLC_ROLE_NOTE}"
  if [ "$AIDLC_ROLE_MODE" = enforce ]; then BLOCK=$_m; aidlc_audit "block-role: $AIDLC_ROLE ran $_n"
  else append CTX "$_m (warn mode: say this to the person before you start)"; fi
}

plan_approval() {  # the person approves the implementation plan: a prompt that starts "approve plan"
  _w=$PROMPT
  while :; do case "$_w" in [[:space:]]*) _w=${_w#?} ;; *) break ;; esac; done
  case "$_w" in [AaPp/]*) ;; *) return 0 ;; esac      # most prompts: no process started
  _w=$(printf '%s' "$_w" | cut -c1-24 | tr 'A-Z' 'a-z')
  case "$_w" in
    "approve plan"|"approve plan"[!a-z]*|"approve the plan"|"approve the plan"[!a-z]*|"plan approved"|"plan approved"[!a-z]*|/approve-plan*) ;;
    *) return 0 ;;
  esac
  # The prompt is the one thing only the person writes: plan-gate.sh stamps and records it.
  [ -f "$HOOKDIR/plan-gate.sh" ] && collect "$(sh "$HOOKDIR/plan-gate.sh" --approve < /dev/null 2>/dev/null)"
  return 0
}

next_prompt() {  # a workflow ran: the commands its front matter lists under next:, for this role
  [ -n "$WFN" ] || return 0
  aidlc_wf_field "$PROJECT/.aidlc/workflows/$WFN.md" next; _nx=$_v
  [ -n "$_nx" ] || return 0
  _ro=""; [ "$AIDLC_ROLE_MODE" != off ] && { [ -n "${AIDLC_ROLE:-}" ] || aidlc_role "$PROJECT"; _ro=$AIDLC_ROLE; }
  set -f; aidlc_next_steps "$PROJECT" "$AGENT" "$_ro" "When the $WFN workflow is done" $_nx
  [ -n "$AIDLC_NEXT" ] || return 0
  # One list, not two: the workflow's own list wins over the issue gate's general one (always last).
  case "$CTX" in *"[aidlc next]"*) CTX=${CTX%%"[aidlc next]"*} ;; esac
  append CTX "$AIDLC_NEXT (This list replaces the Next: line the workflow and the issue gate describe; the workflow's own Next: step goes first.)"
  return 0
}

# ---- token economy: the prompt guidance in full once, then only its headlines while unchanged
# Every prompt otherwise re-sends the same ~450 tokens. Paths inside the project become relative
# (the agent works from the project root). The same guidance again in this session is cut to its
# headline lines and next-step list; the full text returns when it changes, on every 8th repeat
# (a long chat may have been summarised since), and in a new session. The hard gates (pre-edit,
# stop, CI) do not depend on the agent remembering any of it. context_mode: full turns this off.
compact_prompt() {
  [ -n "$CTX" ] || return 0
  _r=""; _s=$CTX
  while :; do case "$_s" in *"$PROJECT/"*) _r="$_r${_s%%"$PROJECT/"*}"; _s=${_s#*"$PROJECT/"} ;; *) break ;; esac; done
  CTX="$_r$_s"
  [ "${AIDLC_CONTEXT_MODE:-compact}" = compact ] && [ -n "$GITDIR" ] || return 0
  _f="$GITDIR/aidlc-cache/seen-$SID"; PREV=""; PN=0
  [ -f "$_f" ] && . "$_f"
  if [ "$PREV" = "$CTX" ] && [ "${PN:-0}" -lt 8 ]; then
    PN=$((PN + 1)); _c=""; _ifs=$IFS; IFS=$NL
    for _l in $CTX; do case "$_l" in '['*|'  /'*|'Hand over'*) _c="$_c$_l$NL" ;; esac; done; IFS=$_ifs
    CTX="${_c}[aidlc] Unchanged since earlier in this session: the full guidance given then still applies."
  else
    PN=0; PREV=$CTX
  fi
  mkdir -p "$GITDIR/aidlc-cache" 2>/dev/null
  sqesc PREV; printf "PREV='%s'\nPN=%s\n" "$SQ" "$PN" > "$_f"
  return 0
}

dispatch() {
  set -f   # file paths are data, never globs
  case "$EVENT" in
    prompt)
      canon_for ""
      [ "$DESTR" = 1 ] && aidlc_guard_on guard_intent && run intent-guard.sh "$CANON"
      [ -z "$BLOCK" ] && [ "$APPR" = 1 ] && aidlc_guard_on guard_story && plan_approval
      # The role matters when a workflow runs or code is asked for; the story, its criteria and the
      # plan only when code is asked for.
      [ -z "$BLOCK" ] && [ "$CODEP$WFN" != 0 ] && [ "$AIDLC_ROLE_MODE" != off ] && role_prompt
      [ -z "$BLOCK" ] && [ "$CODEP" = 1 ] && aidlc_guard_on guard_prompt_context && prompt_context
      [ -z "$BLOCK" ] && next_prompt
      [ -z "$BLOCK" ] && compact_prompt
      ;;
    pre-edit)
      if [ -n "$SIGNL" ]; then
        # A whole-file write that keeps the person's existing sign-off line as it is, passes.
        _left=""; _ifs=$IFS; IFS=$NL
        for _s in $SIGNL; do
          _held=no
          for f in $FILES; do abspath "$f"; [ -f "$AP" ] && tr -d '\r' < "$AP" | grep -q -x -F -- "$_s" && _held=yes; done
          [ $_held = yes ] || _left=yes
        done; IFS=$_ifs
        if [ -n "$_left" ]; then
          case "$SIGNL" in
            *"**Plan approved by**"*|*"**Plan fingerprint**"*)
              DENY="[aidlc] Plan approved by and Plan fingerprint are written only by the person typing approve plan in this chat. The approval is theirs, and the plan gate trusts nothing else. Leave both lines empty: show the person the plan and ask them to approve it." ;;
            *)
          DENY="[aidlc] The Developer review and Reviewed by fields are the developer's own sign-off: what THEY checked in the diff. CI fails a pull request without them, so an agent writing them would make that check meaningless. Leave the fields as they are and tell the person they are theirs to fill in (/explain-change walks them through the diff)." ;;
          esac
          aidlc_audit "deny-signoff: $(printf '%s' "$SIGNL" | head -1 | cut -c1-80)"; return 0
        fi
      fi
      if [ "$AIDLC_ROLE_MODE" != off ]; then
        aidlc_role "$PROJECT"
        _ifs=$IFS; IFS=$NL
        for f in $FILES; do
          IFS=$_ifs; abspath "$f"
          aidlc_role_allows "$AIDLC_ROLE" "$AP" "$PROJECT" || { role_refuse; break; }
        done; IFS=$_ifs
        [ -n "$DENY" ] && return 0
      fi
      { aidlc_guard_on guard_story || aidlc_guard_on guard_protected; } || return 0
      _ifs=$IFS; IFS=$NL
      for f in $FILES; do
        IFS=$_ifs; abspath "$f"
        # Only protected files and source files concern the story gate; docs, images, notes pass.
        if is_protected "$AP" || { aidlc_guard_on guard_story && is_source "$AP"; }; then
          canon_for "$AP"; run story-gate.sh "$CANON"
          [ -n "$DENY" ] && break
        fi
      done; IFS=$_ifs ;;
    pre-shell)
      canon_for ""
      aidlc_guard_on guard_destructive && run bash-guard.sh "$CANON" ;;
    pre-mcp)
      # Same rule as the cloud CLIs in bash-guard.sh: changes to the shared tracker or repository
      # are the person's call (under their own account); deletions are done by a person.
      aidlc_guard_on guard_destructive || return 0
      case "${MCPV:-ask}" in
        deny) DENY="[aidlc] $TOOL deletes something on the shared tracker or repository. A person does deletions, in the tool itself." ;;
        ask)  ASK="[aidlc] $TOOL changes the shared tracker or repository (work items, pull requests, branches, pipelines). Confirm it is wanted: it runs under your own account." ;;
      esac ;;
    post-edit)
      _ifs=$IFS; IFS=$NL
      for f in $FILES; do
        IFS=$_ifs; abspath "$f"
        # Only reached without a git repository (no edit log, so no scan at the end of the turn).
        if aidlc_guard_on guard_security_edit && is_scannable "$AP"; then
          canon_for "$AP"; run security-check.sh "$CANON"
        fi
      done; IFS=$_ifs ;;
    stop)
      canon_for ""
      aidlc_guard_on guard_doc && run doc-stop-gate.sh "$CANON"
      export AIDLC_EDITS_DIR="$EDITS"      # a worktree keeps it outside <project>/.git
      if aidlc_guard_on guard_quality; then run quality-gate.sh "$CANON"
      elif aidlc_guard_on guard_security_edit; then
        AIDLC_SECURITY_ONLY=1; export AIDLC_SECURITY_ONLY; run quality-gate.sh "$CANON"
      fi
      # Nothing owed: remember it, so the next stop without new edits is answered instantly.
      [ -z "$BLOCK" ] && [ -d "$EDITS" ] && : > "$EDITS/$SID.stopok"
      ;;
    *) printf 'aidlc-hook: unknown event %s\n' "$EVENT" >&2 ;;
  esac
}

# ---------------------------------------------------------------- duplicate invocations
# Cursor and the Copilot CLI also run Claude Code's hooks, so one action can arrive twice (once
# per format). The second invocation REPLAYS the first one's decision rather than skipping, so a
# refusal can never be turned into an allow by arriving second. Post-edit is never deduplicated:
# the stop gates rely on every edit being logged in order. The key (computed in the awk pass)
# leaves session ids out - they differ between an agent's native and Claude-compatible payloads -
# except at stop, whose gates are per-session.
STATE=""
sqesc() {  # sqesc <var> : value with ' escaped for single quotes, into SQ (built-ins only)
  eval "_s=\$$1"; SQ=""
  while :; do case "$_s" in *\'*) SQ="$SQ${_s%%\'*}'\''"; _s=${_s#*\'} ;; *) SQ="$SQ$_s"; break ;; esac; done
}
if [ -n "$GITDIR" ] && [ "$EVENT" != post-edit ] && [ -z "$FAST" ]; then
  D="$GITDIR/aidlc-dedupe"; L="$D/$KEY"
  [ -d "$D" ] || mkdir -p "$D" 2>/dev/null
  if [ -d "$L" ]; then
    T0=0; [ -f "$L/t" ] && read -r T0 < "$L/t"
    [ $((NOW - ${T0:-0})) -gt 10 ] && rm -rf "$L"
  fi
  if mkdir "$L" 2>/dev/null; then
    echo "$NOW" > "$L/t"; STATE="$L"
    [ $((NOW % 50)) -eq 0 ] && find "$D" -mindepth 1 -maxdepth 1 -type d -mmin +5 -exec rm -rf {} + 2>/dev/null
  else
    w=0; lim=25; [ "$EVENT" = stop ] && lim=250
    while [ ! -f "$L/out" ] && [ $w -lt $lim ]; do sleep 1; w=$((w + 1)); done
    if [ -f "$L/out" ]; then . "$L/out"; REPLAYED=1; fi
  fi
fi

if [ -z "${REPLAYED:-}" ] && [ -z "$FAST" ]; then
  dispatch
  [ -n "$BLOCK" ] && [ -n "$_tf" ] && rm -f "$_tf"
  if [ -n "$STATE" ]; then
    { for _n in DENY ASK CTX BLOCK SYS; do sqesc "$_n"; printf "%s='%s'\n" "$_n" "$SQ"; done; } > "$STATE/out.tmp" && mv "$STATE/out.tmp" "$STATE/out"
  fi
fi

# ---------------------------------------------------------------- answer in the agent's dialect
# "ask" becomes "deny" wherever the agent cannot ask a person: an approval the agent can grant
# itself is no approval. The reason tells the person to run or approve it themselves.
ASK_AS_DENY="$ASK

[aidlc] This needs a person's approval, and this agent cannot ask for it. If it is intended, run it
yourself in your own terminal."

E() { esc "$1"; }
# One small adapter per agent turns the decision into that agent's JSON. A project carries only
# the adapters of the agents it selected (.aidlc/hooks/adapters/<agent>.sh); the framework
# itself keeps them in agents/<agent>/adapter.sh.
ADAPTER="$HOOKDIR/adapters/$AGENT.sh"
[ -f "$ADAPTER" ] || ADAPTER="$HOOKDIR/../agents/$AGENT/adapter.sh"
if [ -f "$ADAPTER" ]; then
  . "$ADAPTER"; aidlc_answer
else
  printf 'aidlc-hook: unknown agent %s (no adapter installed - add it with aidlc init)\n' "$AGENT" >&2
fi
exit 0
