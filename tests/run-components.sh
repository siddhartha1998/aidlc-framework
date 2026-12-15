#!/bin/sh
# run-components.sh — a project receives only what it chose, and a lightweight install downloads
# only what its projects need.
#   1. golden outputs: Claude-only + .NET, Gemini+Codex + Node, guardrails/processes off
#   2. install.sh: a sparse clone holds bin/engine/context only; init fetches just the chosen parts
#   3. stacks/index.txt matches the stack confs
# usage: run-components.sh <framework-root>
set -u
# Never touch this PC's real PATH, shell startup files or user variables from a test.
export AIDLC_NO_PATH=1 AIDLC_PATH_WINDOWS=no
FW=$(cd "$1" && pwd); A="$FW/bin/aidlc"
T=$(mktemp -d 2>/dev/null || echo "${TMPDIR:-/tmp}/aidlc-comp-$$"); mkdir -p "$T"
pass=0; fail=0
ok_() { pass=$((pass+1)); }
no_() { fail=$((fail+1)); echo "FAIL [$1] ${2:-}"; }
has()   { if [ -e "$2" ]; then ok_; else no_ "$1" "missing ${2#$T/}"; fi; }
hasnt() { if [ -e "$2" ]; then no_ "$1" "should not exist: ${2#$T/}"; else ok_; fi; }
grepf() { if grep -q -E -- "$2" "$3" 2>/dev/null; then ok_; else no_ "$1" "/$2/ not in ${3#$T/}"; fi; }
nogrep(){ if grep -q -E -- "$2" "$3" 2>/dev/null; then no_ "$1" "/$2/ found in ${3#$T/}"; else ok_; fi; }

# ================================================================ 1a. Claude only + .NET
R="$T/claude-dotnet"; mkdir -p "$R"; git -C "$R" init -q
echo '<Project Sdk="Microsoft.NET.Sdk.Web"/>' > "$R/Api.csproj"
sh "$A" init "$R" --yes --structure single --agents claude --ci azure --no-test >/dev/null 2>&1
has   "claude: CLAUDE.md"                     "$R/CLAUDE.md"
grepf "claude: rules are in CLAUDE.md"        '^## Rules that are not negotiable' "$R/CLAUDE.md"
grepf "claude: Claude section in CLAUDE.md"   '^## Claude Code specifics' "$R/CLAUDE.md"
nogrep "claude: no AGENTS import"             '^@AGENTS\.md' "$R/CLAUDE.md"
hasnt "claude: no AGENTS.md"                  "$R/AGENTS.md"
for d in .gemini .codex .cursor .github/hooks .github/prompts; do hasnt "claude: no $d" "$R/$d"; done
has   "claude: claude adapter"                "$R/.aidlc/hooks/adapters/claude.sh"
[ "$(ls "$R/.aidlc/hooks/adapters" | wc -l | tr -d ' ')" = 1 ] && ok_ || no_ "claude: only one adapter" "$(ls "$R/.aidlc/hooks/adapters")"
hasnt "claude: no Windows shim (no Codex/Copilot)" "$R/.aidlc/hooks/aidlc-hook.ps1"
has   "claude: dotnet conf"                   "$R/.aidlc/stacks/dotnet.conf"
[ "$(ls "$R/.aidlc/stacks" | wc -l | tr -d ' ')" = 1 ] && ok_ || no_ "claude: only the dotnet stack" "$(ls "$R/.aidlc/stacks")"
for f in .prettierrc.json eslint.config.mjs ruff.toml .golangci.yml; do hasnt "claude: no $f" "$R/$f"; done
grepf  "claude: .NET code standard"           'NET' "$R/docs/standards/CODE-STANDARD.md"
nogrep "claude: no JavaScript section"        '^## JavaScript' "$R/docs/standards/CODE-STANDARD.md"
hasnt "claude: doc gate off -> no script"     "$R/.aidlc/hooks/doc-stop-gate.sh"
sh "$A" doctor "$R" >/dev/null 2>&1 && ok_ || no_ "claude: doctor clean" "$(sh "$A" doctor "$R" 2>&1 | grep FAIL)"

# ================================================================ 1b. Gemini + Codex + Node
R="$T/gem-node"; mkdir -p "$R"; git -C "$R" init -q
echo '{"dependencies":{"react":"19.0.0"}}' > "$R/package.json"
sh "$A" init "$R" --yes --structure single --agents gemini,codex --ci github --no-test >/dev/null 2>&1
has   "gemini+codex: AGENTS.md"               "$R/AGENTS.md"
hasnt "gemini+codex: no CLAUDE.md"            "$R/CLAUDE.md"
hasnt "gemini+codex: no .claude"              "$R/.claude"
has   "gemini+codex: gemini settings"         "$R/.gemini/settings.json"
has   "gemini+codex: codex hooks"             "$R/.codex/hooks.json"
has   "gemini+codex: Windows shim for Codex"  "$R/.aidlc/hooks/aidlc-hook.ps1"
has   "gemini+codex: gemini adapter"          "$R/.aidlc/hooks/adapters/gemini.sh"
has   "gemini+codex: codex adapter"           "$R/.aidlc/hooks/adapters/codex.sh"
hasnt "gemini+codex: no claude adapter"       "$R/.aidlc/hooks/adapters/claude.sh"
has   "gemini+codex: node conf"               "$R/.aidlc/stacks/node.conf"
hasnt "gemini+codex: no dotnet conf"          "$R/.aidlc/stacks/dotnet.conf"
has   "gemini+codex: prettier config"         "$R/.prettierrc.json"
# the installed engine answers through the installed adapters only
out=$(printf '%s' '{"tool_input":{"command":"git push --force origin main"}}' | CLAUDE_PROJECT_DIR="$R" sh "$R/.aidlc/hooks/aidlc-hook.sh" codex pre-shell 2>&1)
case "$out" in *'"permissionDecision":"deny"'*) ok_ ;; *) no_ "gemini+codex: vendored engine answers codex" "$out" ;; esac
rm -rf "$R/.git/aidlc-dedupe"
out=$(printf '%s' '{"tool_input":{"command":"git push --force origin main"}}' | CLAUDE_PROJECT_DIR="$R" sh "$R/.aidlc/hooks/aidlc-hook.sh" claude pre-shell 2>&1)
case "$out" in *"no adapter installed"*) ok_ ;; *) no_ "gemini+codex: claude not installed -> said so" "$out" ;; esac

# ================================================================ 1b2. one project, two stacks (ASP.NET + Angular ClientApp)
R="$T/fullstack"; mkdir -p "$R/ClientApp/src/app"; git -C "$R" init -q
echo '<Project Sdk="Microsoft.NET.Sdk.Web"></Project>' > "$R/Shop.Web.csproj"
echo '{"dependencies":{"@angular/core":"21.0.0"}}' > "$R/ClientApp/package.json"; echo '{}' > "$R/ClientApp/angular.json"
sh "$A" init "$R" --yes --structure single --agents claude --ci azure --no-test >/dev/null 2>&1
grepf "fullstack: both stacks"            '^stacks: dotnet node' "$R/aidlc.yaml"
grepf "fullstack: both frameworks"        '^frameworks: aspnetcore angular' "$R/aidlc.yaml"
grepf "fullstack: role"                   '^part_role: fullstack' "$R/aidlc.yaml"
grepf "fullstack: npm runs in ClientApp"  '^build_cmd: dotnet build.* && \(cd ClientApp && npm ci' "$R/aidlc.yaml"
grepf "fullstack: tests in each folder"   '^test_cmd: dotnet test.* && \(cd ClientApp && npm test' "$R/aidlc.yaml"
has   "fullstack: angular tool config next to the app" "$R/ClientApp/.prettierrc.json"
hasnt "fullstack: not at the repo root"   "$R/.prettierrc.json"
grepf "fullstack: .NET section"           '^## \.NET' "$R/docs/standards/CODE-STANDARD.md"
grepf "fullstack: JS/TS section"          '^## JavaScript' "$R/docs/standards/CODE-STANDARD.md"
out=$(cd "$R" && sh .aidlc/hooks/code-standard.sh --list-stacks 2>&1)
case "$out" in *"node"*"roots: ClientApp"*) ok_ ;; *) no_ "fullstack: node checks run from ClientApp" "$out" ;; esac

# ================================================================ 1c. switches off -> files absent; sync follows aidlc.yaml
R="$T/minimal"; mkdir -p "$R"; git -C "$R" init -q; echo 'x = 1' > "$R/app.py"; echo 'flask' > "$R/requirements.txt"
sh "$A" init "$R" --yes --structure single --agents claude --ci none --no-test >/dev/null 2>&1
sed -i.bak 's/^guard_intent: on/guard_intent: off/; s/^guard_prompt_context: on/guard_prompt_context: off/; s/^process_ba: on/process_ba: off/; s/^process_qa: on/process_qa: off/' "$R/aidlc.yaml" && rm -f "$R/aidlc.yaml.bak"
sh "$A" sync "$R" >/dev/null 2>&1
hasnt "off: intent guard script removed"   "$R/.aidlc/hooks/intent-guard.sh"
hasnt "off: prompt gate script removed"    "$R/.aidlc/hooks/prompt-gate.sh"
hasnt "off: BA off -> no extract-text"     "$R/.aidlc/hooks/extract-text.sh"
hasnt "off: BA+QA off -> no trace-check"   "$R/.aidlc/hooks/trace-check.sh"
hasnt "off: BA off -> no write-brd"        "$R/.aidlc/workflows/write-brd.md"
has   "off: protected files always guarded" "$R/.aidlc/hooks/story-gate.sh"
sh "$A" doctor "$R" >/dev/null 2>&1 && ok_ || no_ "off: doctor clean after sync" "$(sh "$A" doctor "$R" 2>&1 | grep FAIL)"
sed -i.bak 's/^guard_intent: off/guard_intent: on/' "$R/aidlc.yaml" && rm -f "$R/aidlc.yaml.bak"
sh "$A" doctor "$R" 2>&1 | grep -q 'missing for switched-on guardrails: intent-guard.sh' && ok_ || no_ "off->on: doctor asks for sync"
sh "$A" sync "$R" >/dev/null 2>&1
has   "off->on: sync adds the script"      "$R/.aidlc/hooks/intent-guard.sh"

# ================================================================ 2. lightweight install + on-demand fetch
if git sparse-checkout -h 2>&1 | grep -q 'usage: git sparse-checkout'; then
  SRC="$T/fw-src"; mkdir -p "$SRC"
  (cd "$FW" && tar -cf - --exclude=.git --exclude=tests . ) | (cd "$SRC" && tar -xf -)
  git -C "$SRC" init -q; git -C "$SRC" add -A 2>/dev/null
  git -C "$SRC" -c user.email=t@example.com -c user.name=t commit -qm fw; git -C "$SRC" tag v0.4.0
  HOME_DIR="$T/home"
  AIDLC_REPO="file://$SRC" AIDLC_REF=v0.4.0 AIDLC_HOME="$HOME_DIR" sh "$FW/install.sh" >/dev/null 2>&1
  has   "install: CLI"                     "$HOME_DIR/bin/aidlc"
  has   "install: engine"                  "$HOME_DIR/engine/aidlc-hook.sh"
  has   "install: stack index"             "$HOME_DIR/stacks/index.txt"
  for d in agents/claude agents/gemini processes/ba stacks/dotnet stacks/node standards ci/azure; do hasnt "install: $d not downloaded yet" "$HOME_DIR/$d"; done
  P="$T/lite-proj"; mkdir -p "$P"; git -C "$P" init -q; echo '<Project/>' > "$P/Api.csproj"
  sh "$HOME_DIR/bin/aidlc" init "$P" --yes --structure single --agents claude --ci azure --no-test >/dev/null 2>&1
  for d in agents/claude stacks/dotnet processes/core processes/ba standards ci/azure; do has "fetch: $d fetched on demand" "$HOME_DIR/$d"; done
  for d in agents/gemini agents/codex stacks/node stacks/python ci/github; do hasnt "fetch: $d still not downloaded" "$HOME_DIR/$d"; done
  has   "lite: project got CLAUDE.md"      "$P/CLAUDE.md"
  has   "lite: project got the dotnet conf" "$P/.aidlc/stacks/dotnet.conf"
  sh "$HOME_DIR/bin/aidlc" doctor "$P" >/dev/null 2>&1 && ok_ || no_ "lite: doctor clean" "$(sh "$HOME_DIR/bin/aidlc" doctor "$P" 2>&1 | grep FAIL)"
else
  echo "(git sparse-checkout unavailable - install test skipped)"
fi

# ================================================================ 3. stack index is current
exp=$(for c in "$FW"/stacks/*/stack.conf; do
  n=$(sed -n 's/^name:[[:space:]]*//p' "$c" | head -1 | tr -d '\r')
  printf '%s|%s|%s\n' "$n" "$(sed -n 's/^detect:[[:space:]]*//p' "$c" | head -1 | tr -d '\r')" "$(sed -n 's/^frameworks:[[:space:]]*//p' "$c" | head -1 | tr -d '\r')"
done)
got=$(grep -v '^#' "$FW/stacks/index.txt" | tr -d '\r')
[ "$exp" = "$got" ] && ok_ || no_ "stacks/index.txt is stale - run: aidlc index"

rm -rf "$T"
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
