#!/bin/sh
# run-connect.sh — board and repository connections: the tracker / connect wizard answers, MCP
# server configs per agent (no secret written), the MCP tool guard in every agent's dialect, the
# protected MCP configs, re-running init on an older project, and `aidlc connect --check` with
# stand-in az / gh / glab commands.
# usage: run-connect.sh <framework-root>
set -u
# Never touch this PC's real PATH, shell startup files or user variables from a test.
export AIDLC_NO_PATH=1 AIDLC_PATH_WINDOWS=no
FW=$(cd "$1" && pwd); A="$FW/bin/aidlc"; H="$FW/engine"
T=$(mktemp -d 2>/dev/null || echo "${TMPDIR:-/tmp}/aidlc-connect-$$"); mkdir -p "$T"
pass=0; fail=0
ok_()  { pass=$((pass+1)); }
no_()  { fail=$((fail+1)); echo "FAIL [$1] ${2:-}"; }
has()  { if [ -e "$2" ]; then ok_; else no_ "$1" "missing ${2#$T/}"; fi; }
hasnt(){ if [ -e "$2" ]; then no_ "$1" "should not exist: ${2#$T/}"; else ok_; fi; }
grepf(){ if grep -q -E -- "$2" "$3" 2>/dev/null; then ok_; else no_ "$1" "/$2/ not in ${3#$T/}"; fi; }
nogrep(){ if grep -q -E -- "$2" "$3" 2>/dev/null; then no_ "$1" "/$2/ found in ${3#$T/}"; else ok_; fi; }
valid_json() { command -v node >/dev/null 2>&1 || return 0
  node -e 'JSON.parse(require("fs").readFileSync(process.argv[1],"utf8"))' "$2" 2>/dev/null && ok_ || no_ "$1" "invalid JSON ${2#$T/}"; }
outhas() { case "$2" in *"$3"*) ok_ ;; *) no_ "$1" "output lacks: $3 :: $(printf '%s' "$2" | tr '\n' ' ' | cut -c1-300)" ;; esac; }

# ================================================================ 1. Azure DevOps, every agent, cli + mcp
R="$T/ado"; mkdir -p "$R"; git -C "$R" init -q
git -C "$R" remote add origin "https://imark@dev.azure.com/imarkdevops/Fewa%20TMS/_git/api"
echo '<Project Sdk="Microsoft.NET.Sdk"/>' > "$R/Api.csproj"
sh "$A" init "$R" --yes --agents claude,gemini,codex,cursor,copilot --connect both --ci azure --no-test >/dev/null 2>&1
grepf "ado: tracker detected from the remote" '^tracker: azure' "$R/aidlc.yaml"
grepf "ado: connect recorded"        '^connect: both' "$R/aidlc.yaml"
grepf "ado: organisation from the remote" '^ado_org: https://dev.azure.com/imarkdevops$' "$R/aidlc.yaml"
grepf "ado: project from the remote" '^ado_project: Fewa TMS$' "$R/aidlc.yaml"
grepf "ado: .mcp.json (Claude + Copilot)" '"azure-devops".*"@azure-devops/mcp", "imarkdevops"' "$R/.mcp.json"
grepf "ado: default project for the server" '"ado_mcp_project": "Fewa TMS"' "$R/.mcp.json"
valid_json "ado: .mcp.json is JSON" "$R/.mcp.json"
grepf "ado: cursor mcp.json"         '@azure-devops/mcp' "$R/.cursor/mcp.json"
valid_json "ado: cursor mcp.json is JSON" "$R/.cursor/mcp.json"
grepf "ado: codex config.toml"       '^\[mcp_servers\.azure-devops\]' "$R/.codex/config.toml"
grepf "ado: gemini mcpServers"       '"mcpServers"' "$R/.gemini/settings.json"
grepf "ado: gemini server untrusted (asks the person)" '"trust": false' "$R/.gemini/settings.json"
valid_json "ado: gemini settings still JSON" "$R/.gemini/settings.json"
grepf "ado: claude checks MCP calls" 'mcp__\.\*.*pre-mcp' "$R/.claude/settings.json"
grepf "ado: gemini checks MCP calls" 'pre-mcp' "$R/.gemini/settings.json"
grepf "ado: codex checks MCP calls"  '\^mcp__\.\*.*pre-mcp' "$R/.codex/hooks.json"
grepf "ado: cursor checks MCP calls" 'beforeMCPExecution.*pre-mcp' "$R/.cursor/hooks.json"
nogrep "ado: no token written anywhere" '(PAT|pat|token)"?[[:space:]]*[:=][[:space:]]*"[A-Za-z0-9]{8,}' "$R/.mcp.json"
grepf "ado: agents told how to reach the board" 'aidlc connect' "$R/AGENTS.md"
has   "ado: sync-board workflow (BA on)" "$R/.aidlc/workflows/sync-board.md"
has   "ado: sync-board as a Claude command" "$R/.claude/commands/sync-board.md"
out=$(sh "$A" doctor "$R" 2>&1)
outhas "ado: doctor names the tracker" "$out" "tracker: azure via both"
case "$out" in *"does not check MCP"*) no_ "ado: doctor sees the MCP hooks" "$out" ;; *) ok_ ;; esac

# re-run: nothing duplicated
sh "$A" init "$R" --yes --agents claude,gemini,codex,cursor,copilot --connect both --ci azure --no-test >/dev/null 2>&1
n=$(grep -c '"azure-devops"' "$R/.mcp.json"); [ "$n" = 1 ] && ok_ || no_ "ado: re-run keeps one server entry" "$n"
n=$(grep -c '^\[mcp_servers\.azure-devops\]' "$R/.codex/config.toml"); [ "$n" = 1 ] && ok_ || no_ "ado: re-run keeps one codex entry" "$n"
n=$(grep -c 'pre-mcp' "$R/.claude/settings.json"); [ "$n" = 1 ] && ok_ || no_ "ado: re-run keeps one MCP hook" "$n"

# ================================================================ 2. GitHub and GitLab
R="$T/gh"; mkdir -p "$R"; git -C "$R" init -q; git -C "$R" remote add origin https://github.com/o/r.git; echo 'x = 1' > "$R/a.py"
sh "$A" init "$R" --yes --agents claude,cursor,codex --connect both --ci github --no-test >/dev/null 2>&1
grepf "gh: tracker github"           '^tracker: github' "$R/aidlc.yaml"
grepf "gh: hosted GitHub server"     '"url": "https://api.githubcopilot.com/mcp/"' "$R/.mcp.json"
grepf "gh: the person's own token, from the environment" 'Bearer \$\{GITHUB_TOKEN\}' "$R/.mcp.json"
grepf "gh: cursor env syntax"        'Bearer \$\{env:GITHUB_TOKEN\}' "$R/.cursor/mcp.json"
grepf "gh: codex token variable"     '^bearer_token_env_var = "GITHUB_TOKEN"' "$R/.codex/config.toml"
R="$T/gl"; mkdir -p "$R"; git -C "$R" init -q; git -C "$R" remote add origin git@gitlab.example.com:team/app.git; echo '{}' > "$R/package.json"
sh "$A" init "$R" --yes --agents gemini --connect mcp --ci gitlab --no-test >/dev/null 2>&1
grepf "gl: tracker gitlab"           '^tracker: gitlab' "$R/aidlc.yaml"
grepf "gl: instance from the remote" '^gitlab_url: https://gitlab.example.com$' "$R/aidlc.yaml"
grepf "gl: built-in server, streamable HTTP" '"httpUrl": "https://gitlab.example.com/api/v4/mcp"' "$R/.gemini/settings.json"
R="$T/cli"; mkdir -p "$R"; git -C "$R" init -q; git -C "$R" remote add origin https://github.com/o/r.git; echo 'x = 1' > "$R/a.py"
sh "$A" init "$R" --yes --agents claude --no-test >/dev/null 2>&1
grepf "cli: the default is the CLI"  '^connect: cli' "$R/aidlc.yaml"
hasnt "cli: no MCP config unless chosen" "$R/.mcp.json"
grepf "cli: MCP calls still checked (a person may add a server)" 'pre-mcp' "$R/.claude/settings.json"

# ================================================================ 3. an older project gains the MCP hook on re-run, its own hooks kept
R="$T/old"; mkdir -p "$R/.claude"; git -C "$R" init -q; echo 'x = 1' > "$R/a.py"
printf '%s\n' '{"hooks":{"PreToolUse":[{"matcher":"Read","hooks":[{"type":"command","command":"echo mine"}]},' \
  '{"matcher":"Bash|PowerShell","hooks":[{"type":"command","command":"sh \"$CLAUDE_PROJECT_DIR/.aidlc/hooks/aidlc-hook.sh\" claude pre-shell","timeout":25}]}]}}' > "$R/.claude/settings.json"
if command -v node >/dev/null 2>&1 || command -v python3 >/dev/null 2>&1 || command -v python >/dev/null 2>&1; then
  sh "$A" init "$R" --yes --agents claude --no-test >/dev/null 2>&1
  grepf "old: MCP hook added on re-run" 'pre-mcp' "$R/.claude/settings.json"
  grepf "old: the team's own hook kept"  'echo mine' "$R/.claude/settings.json"
  n=$(grep -c 'claude pre-shell' "$R/.claude/settings.json"); [ "$n" = 1 ] && ok_ || no_ "old: shell hook not duplicated" "$n"
fi

# ================================================================ 4. the MCP tool guard, in every dialect
P="$T/ado"
mcp() {  # mcp <agent> <tool> -> the hook's answer
  rm -rf "$P/.git/aidlc-dedupe"
  printf '{"session_id":"s","cwd":"%s","tool_name":"%s","tool_input":{"title":"x"}}' "$P" "$2" | CLAUDE_PROJECT_DIR="$P" sh "$H/aidlc-hook.sh" "$1" pre-mcp 2>&1
}
want() {  # want <label> <expected: allow|ask|deny|silent> <output>
  got=allow
  case "$3" in *'"deny"'*) got=deny ;; *'"ask"'*) got=ask ;; '') got=silent ;; esac
  [ "$2" = "$got" ] && ok_ || no_ "$1" "want $2 got $got :: $(printf '%s' "$3" | cut -c1-200)"
}
want "claude: read passes"              silent "$(mcp claude mcp__azure-devops__wit_get_work_item)"
want "claude: list passes"              silent "$(mcp claude mcp__github__list_pull_requests)"
want "claude: create asks"              ask    "$(mcp claude mcp__azure-devops__wit_create_work_item)"
want "claude: PR create asks"           ask    "$(mcp claude mcp__azure-devops__repo_create_pull_request)"
want "claude: merge asks"               ask    "$(mcp claude mcp__github__merge_pull_request)"
want "claude: pipeline run asks"        ask    "$(mcp claude mcp__azure-devops__pipelines_run_pipeline)"
want "claude: push asks"                ask    "$(mcp claude mcp__github__push_files)"
want "claude: delete denied"            deny   "$(mcp claude mcp__github__delete_file)"
want "claude: unknown verb asks"        ask    "$(mcp claude mcp__gitlab__frobnicate)"
want "codex: delete denied"             deny   "$(mcp codex mcp__github__delete_file)"
want "codex: create left to Codex's own approval" silent "$(mcp codex mcp__github__create_issue)"
want "gemini: delete denied"            deny   "$(mcp gemini mcp_github_delete_file)"
want "gemini: create left to Gemini's confirmation" silent "$(mcp gemini mcp_gitlab_create_issue)"
want "gemini: read passes"              silent "$(mcp gemini mcp_gitlab_get_issue)"
want "cursor: create asks"              ask    "$(mcp cursor create_pull_request)"
want "cursor: delete denied"            deny   "$(mcp cursor delete_branch)"
out=$(mcp cursor search_code); outhas "cursor: read allowed explicitly" "$out" '"permission":"allow"'
sed -i.bak 's/^guard_destructive: on/guard_destructive: off/' "$P/aidlc.yaml" && rm -f "$P/aidlc.yaml.bak"
want "switch off: delete no longer checked" silent "$(mcp claude mcp__github__delete_file)"
sed -i.bak 's/^guard_destructive: off/guard_destructive: on/' "$P/aidlc.yaml" && rm -f "$P/aidlc.yaml.bak"

# MCP configs are guardrail files: the agent may not add a server to them
edit() { rm -rf "$P/.git/aidlc-dedupe"; printf '{"session_id":"s","cwd":"%s","tool_name":"Edit","tool_input":{"file_path":"%s"}}' "$P" "$2" | CLAUDE_PROJECT_DIR="$P" sh "$H/aidlc-hook.sh" "$1" pre-edit 2>&1; }
want "protected: .mcp.json"         deny "$(edit claude "$P/.mcp.json")"
want "protected: .cursor/mcp.json"  deny "$(edit claude "$P/.cursor/mcp.json")"

# ================================================================ 5. aidlc connect --check, with stand-in CLIs
B="$T/bin"; mkdir -p "$B"
printf '#!/bin/sh\ncase "$*" in "auth status"*) exit 0 ;; "api user"*) echo octo ;; esac\nexit 0\n' > "$B/gh"
printf '#!/bin/sh\ncase "$*" in "auth status"*) exit 1 ;; esac\nexit 0\n' > "$B/glab"
printf '#!/bin/sh\ncase "$*" in "account show --query"*) echo dev@example.com ;; "devops configure --list"*) printf "[defaults]\\norganization = https://dev.azure.com/imarkdevops\\n" ;; esac\nexit 0\n' > "$B/az"
chmod +x "$B/gh" "$B/glab" "$B/az"
# The answer must not depend on this PC's own Git settings (a fresh Linux has no credential helper).
git -C "$T/gh" config credential.helper manager
out=$(cd "$T/gh" && PATH="$B:$PATH" GITHUB_TOKEN=x sh "$A" connect . --check 2>&1 < /dev/null); rc=$?
outhas "connect gh: signed in"        "$out" "gh signed in (octo)"
outhas "connect gh: MCP registered"   "$out" "MCP server registered in .mcp.json"
outhas "connect gh: token from env"   "$out" "GITHUB_TOKEN is set"
[ $rc -eq 0 ] && ok_ || no_ "connect gh: nothing to fix -> exit 0" "$rc :: $out"
out=$(cd "$T/gh" && PATH="$B:$PATH" GITHUB_TOKEN= sh "$A" connect . --check 2>&1 < /dev/null); rc=$?
outhas "connect gh: missing token explained" "$out" "gh auth token"
[ $rc -ne 0 ] && ok_ || no_ "connect gh: something to fix -> exit 1" "$rc"
out=$(cd "$T/gl" && PATH="$B:$PATH" sh "$A" connect . --check 2>&1 < /dev/null)
outhas "connect gl: MCP only, no CLI check" "$out" "via: mcp"
out=$(cd "$T/ado" && PATH="$B:$PATH" sh "$A" connect . --check 2>&1 < /dev/null)
outhas "connect ado: extension"      "$out" "az + azure-devops extension"
outhas "connect ado: signed in"      "$out" "az signed in as dev@example.com"
outhas "connect ado: defaults match" "$out" "default organisation: https://dev.azure.com/imarkdevops"
R="$T/glcli"; mkdir -p "$R"; git -C "$R" init -q; git -C "$R" remote add origin https://gitlab.com/t/a.git; echo '{}' > "$R/package.json"
sh "$A" init "$R" --yes --agents claude --no-test >/dev/null 2>&1
out=$(cd "$R" && PATH="$B:$PATH" sh "$A" connect . --check 2>&1 < /dev/null)
outhas "connect glab: not signed in, command shown" "$out" "run: glab auth login"

rm -rf "$T"
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
