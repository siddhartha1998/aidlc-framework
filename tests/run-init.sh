#!/bin/sh
# run-init.sh — the installer for every project structure: single, combined monorepo, combined
# workspace (DataPlane model); every agent's config; per-process and per-standard generation;
# idempotence; doctor; sync.
# usage: run-init.sh <framework-root>
set -u
. "$(dirname "$0")/no-tty.sh"   # 'aidlc join' asks on the terminal when there is one
# Never touch this PC's real PATH, shell startup files or user variables from a test.
export AIDLC_NO_PATH=1 AIDLC_PATH_WINDOWS=no
FW=$(cd "$1" && pwd); A="$FW/bin/aidlc"
T=$(mktemp -d 2>/dev/null || echo "${TMPDIR:-/tmp}/aidlc-init-$$"); mkdir -p "$T"
pass=0; fail=0
ok_()  { pass=$((pass+1)); }
no_()  { fail=$((fail+1)); echo "FAIL [$1] ${2:-}"; }
has()  { if [ -e "$2" ]; then ok_; else no_ "$1" "missing ${2#$T/}"; fi; }
hasnt(){ if [ -e "$2" ]; then no_ "$1" "should not exist: ${2#$T/}"; else ok_; fi; }
grepf(){ if grep -q -E -- "$2" "$3" 2>/dev/null; then ok_; else no_ "$1" "/$2/ not in ${3#$T/}"; fi; }
nogrep(){ if grep -q -E -- "$2" "$3" 2>/dev/null; then no_ "$1" "/$2/ found in ${3#$T/}"; else ok_; fi; }
valid_json() { command -v node >/dev/null 2>&1 || return 0
  node -e 'JSON.parse(require("fs").readFileSync(process.argv[1],"utf8"))' "$2" 2>/dev/null && ok_ || no_ "$1" "invalid JSON ${2#$T/}"; }
no_placeholders() { for f in $(find "$2" -type f \( -name '*.md' -o -name '*.yml' -o -name '*.yaml' \) -not -path '*/templates/*' -not -path '*/.aidlc/*' 2>/dev/null); do
  grep -q '{{[A-Z_]*}}' "$f" && no_ "$1" "unfilled placeholder in ${f#$T/}"; done; ok_; }

# ================================================================ 1. single repo, all five agents
R="$T/single"; mkdir -p "$R/src"; git -C "$R" init -q
echo '{"dependencies":{"@angular/core":"21.0.0"}}' > "$R/package.json"; echo '{}' > "$R/angular.json"
out=$(sh "$A" init "$R" --yes --structure single --agents claude,gemini,codex,cursor,copilot --ci github 2>&1)
case "$out" in *"Self-test passed."*) ok_ ;; *) no_ "single: self-test runs after init and passes" "$(printf "%s" "$out" | grep -E "FAIL|Self-test" | head -5)" ;; esac
grepf "single: structure"        '^structure: single' "$R/aidlc.yaml"
grepf "single: node detected"    '^stacks: node' "$R/aidlc.yaml"
grepf "single: angular detected" '^frameworks: angular' "$R/aidlc.yaml"
grepf "single: frontend role"    '^part_role: frontend' "$R/aidlc.yaml"
grepf "single: new repo enforces" '^gate_mode: enforce' "$R/aidlc.yaml"
for p in ba qa dev pm ops; do grepf "single: process_$p on" "^process_$p: on" "$R/aidlc.yaml"; done
has  "engine"             "$R/.aidlc/hooks/aidlc-hook.sh"
has  "ps1 shim"           "$R/.aidlc/hooks/aidlc-hook.ps1"
has  "code-standard"      "$R/.aidlc/hooks/code-standard.sh"
has  "stack conf"         "$R/.aidlc/stacks/node.conf"
has  "workflows"          "$R/.aidlc/workflows/write-story.md"
grepf "VERSION shas"      '^\.aidlc/hooks/aidlc-hook\.sh: [0-9a-f]{16}' "$R/.aidlc/VERSION"
grepf "claude hooks"      'aidlc-hook\.sh.*claude pre-edit' "$R/.claude/settings.json"
grepf "gemini hooks"      'aidlc-hook\.sh.*gemini pre-shell' "$R/.gemini/settings.json"
grepf "codex hooks"       'apply_patch' "$R/.codex/hooks.json"
grepf "cursor hooks"      'beforeShellExecution' "$R/.cursor/hooks.json"
grepf "copilot hooks"     'agentStop' "$R/.github/hooks/aidlc.json"
for f in .claude/settings.json .gemini/settings.json .codex/hooks.json .cursor/hooks.json .github/hooks/aidlc.json; do valid_json "json $f" "$R/$f"; done
has  "claude wrapper"     "$R/.claude/commands/write-story.md"
has  "gemini wrapper"     "$R/.gemini/commands/aidlc/test-plan.toml"
has  "cursor wrapper"     "$R/.cursor/commands/release-plan.md"
has  "copilot wrapper"    "$R/.github/prompts/sprint-plan.prompt.md"
grepf "AGENTS index"      'write-story' "$R/AGENTS.md"
grepf "CLAUDE imports"    '@AGENTS.md' "$R/CLAUDE.md"
for d in GIT CODE SECURITY; do has "$d standard" "$R/docs/standards/$d-STANDARD.md"; done
grepf "code standard has the node section" '^## ' "$R/docs/standards/CODE-STANDARD.md"
has  "prettier config"    "$R/.prettierrc.json"
has  "editorconfig"       "$R/.editorconfig"
has  "pre-commit"         "$R/.githooks/pre-commit"
has  "commit-msg"         "$R/.githooks/commit-msg"
has  "github CI"          "$R/.github/workflows/aidlc.yml"
has  "PR template"        "$R/.github/pull_request_template.md"
has  "story template"     "$R/docs/templates/story-template.md"
has  "test-plan template" "$R/docs/templates/test-plan-template.md"
has  "memory"             "$R/docs/memory.md"
no_placeholders "single: no placeholders left" "$R"
sh "$A" doctor "$R" >/dev/null 2>&1 && ok_ || no_ "single: doctor clean" "$(sh "$A" doctor "$R" 2>&1 | grep FAIL)"
n=$(sh "$A" init "$R" --yes --structure single --agents claude,gemini,codex,cursor,copilot --ci github --no-test 2>&1 | grep -c '\[add\]')
[ "$n" -le 1 ] && ok_ || no_ "single: second init adds (almost) nothing" "$n adds"
echo '# tampered' >> "$R/.aidlc/hooks/story-gate.sh"
sh "$A" doctor "$R" 2>&1 | grep -q 'edited locally' && ok_ || no_ "doctor catches a tampered engine"
sh "$A" sync "$R" >/dev/null 2>&1; sh "$A" doctor "$R" >/dev/null 2>&1 && ok_ || no_ "sync repairs it"

# ================================================================ 2. combined monorepo
R="$T/mono"; mkdir -p "$R/backend/src" "$R/frontend/src"; git -C "$R" init -q
echo '<Project Sdk="Microsoft.NET.Sdk"/>' > "$R/backend/Api.csproj"
echo '{"dependencies":{"@angular/core":"21.0.0"}}' > "$R/frontend/package.json"
sh "$A" init "$R" --yes --agents claude --ci azure --no-test >/dev/null 2>&1
grepf "mono: detected as combined"  '^structure: combined' "$R/aidlc.yaml"
grepf "mono: layout"                '^layout: monorepo' "$R/aidlc.yaml"
grepf "mono: parts"                 '^parts: backend=backend frontend=frontend' "$R/aidlc.yaml"
grepf "mono: backend overlay"       '^stacks: dotnet' "$R/backend/aidlc.yaml"
grepf "mono: frontend overlay"      '^stacks: node' "$R/frontend/aidlc.yaml"
has  "mono: nested CLAUDE.md (Claude-only)" "$R/backend/CLAUDE.md"
hasnt "mono: no AGENTS.md for Claude-only" "$R/backend/AGENTS.md"
grepf "mono: parts table"           '`frontend/`' "$R/CLAUDE.md"
grepf "mono: per-part code standard" '^# Part: backend/' "$R/docs/standards/CODE-STANDARD.md"
grepf "mono: build runs each part"  'cd backend && ' "$R/azure-pipelines.yml"
has  "mono: one engine at the root" "$R/.aidlc/hooks/aidlc-hook.sh"
hasnt "mono: no engine per part"    "$R/backend/.aidlc"
has  "mono: frontend tool config in the part" "$R/frontend/.prettierrc.json"
no_placeholders "mono: no placeholders left" "$R"
# layered config: a backend file sees dotnet and the root's guardrails
out=$(. "$FW/engine/aidlc-config.sh"; aidlc_load "$R/backend/src"; printf '%s|%s|%s' "$AIDLC_STACKS" "$AIDLC_PROJECT_NAME" "$AIDLC_G_guard_story")
[ "$out" = "dotnet|mono|on" ] && ok_ || no_ "mono: layered config" "$out"
sh "$A" doctor "$R" >/dev/null 2>&1 && ok_ || no_ "mono: doctor clean" "$(sh "$A" doctor "$R" 2>&1 | grep FAIL)"

# ================================================================ 3. combined workspace (DataPlane model)
R="$T/ws"; mkdir -p "$R/aaid_artifacts" "$R/backend" "$R/frontend"; git -C "$R" init -q
git -C "$R/backend" init -q; echo '<Project Sdk="Microsoft.NET.Sdk"/>' > "$R/backend/Api.csproj"
git -C "$R/frontend" init -q; echo '{"dependencies":{"react":"19.0.0"}}' > "$R/frontend/package.json"
sh "$A" init "$R" --yes --agents claude,cursor --ci azure --no-test >/dev/null 2>&1
grepf "ws: layout detected"         '^layout: workspace' "$R/aidlc.yaml"
grepf "ws: root is the planning repo" '^repo_role: planning' "$R/aidlc.yaml"
grepf "ws: dataplane ids"           '^id_shape_types: yes' "$R/aidlc.yaml"
has  "ws: stories live in the planning repo" "$R/aaid_artifacts/templates/story-template.md"
has  "ws: planning repo agents"     "$R/.claude/settings.json"
hasnt "ws: no CI in the planning repo" "$R/azure-pipelines.yml"
hasnt "ws: no code standard in the planning repo" "$R/docs/standards/CODE-STANDARD.md"
grepf "ws: parts ignored by the planning repo" '^backend/$' "$R/.gitignore"
for p in backend frontend; do
  grepf "ws: $p points at the planning repo" '^planning_root: \.\.' "$R/$p/aidlc.yaml"
  has  "ws: $p engine"           "$R/$p/.aidlc/hooks/aidlc-hook.sh"
  has  "ws: $p agent hooks"      "$R/$p/.claude/settings.json"
  has  "ws: $p cursor hooks"     "$R/$p/.cursor/hooks.json"
  has  "ws: $p CI"               "$R/$p/azure-pipelines.yml"
  has  "ws: $p code standard"    "$R/$p/docs/standards/CODE-STANDARD.md"
  has  "ws: $p pre-commit"       "$R/$p/.githooks/pre-commit"
  hasnt "ws: $p keeps no stories" "$R/$p/aaid_artifacts"
done
grepf "ws: react detected"          '^frameworks: react' "$R/frontend/aidlc.yaml"
nogrep "ws: backend has no BA workflows" 'write-prd' "$R/backend/.aidlc/VERSION"
grepf  "ws: planning repo has BA workflows" 'write-prd' "$R/.aidlc/VERSION"
no_placeholders "ws: no placeholders left" "$R"
sh "$A" doctor "$R" >/dev/null 2>&1 && ok_ || no_ "ws: doctor clean (root and parts)" "$(sh "$A" doctor "$R" 2>&1 | grep FAIL)"

# ================================================================ 4. existing repo, own files, processes off
R="$T/old"; mkdir -p "$R/src/main/java" "$R/.claude"
git -C "$R" init -q; echo '<project/>' > "$R/pom.xml"; echo 'class A {}' > "$R/src/main/java/A.java"
echo '{"permissions":{"allow":["Bash(mvn:*)"]}}' > "$R/.claude/settings.json"
echo '# Existing agents file' > "$R/AGENTS.md"
git -C "$R" add -A 2>/dev/null; git -C "$R" -c user.email=t@example.com -c user.name=t commit -qm init
# BA off, PM off, Ops off, security standard off - answers piped through the wizard is not
# possible without a tty, so the generated aidlc.yaml is edited and init re-run instead.
sh "$A" init "$R" --yes --ci azure --no-test >/dev/null 2>&1
grepf "old: existing repo observes" '^gate_mode: observe' "$R/aidlc.yaml"
grepf "old: java detected"          '^stacks: java' "$R/aidlc.yaml"
grepf "old: claude detected"        '^agents: claude' "$R/aidlc.yaml"
if command -v node >/dev/null 2>&1 || command -v python3 >/dev/null 2>&1 || command -v python >/dev/null 2>&1; then
  grepf "old: existing settings kept" 'Bash\(mvn' "$R/.claude/settings.json"
  grepf "old: hooks merged in"        'aidlc-hook' "$R/.claude/settings.json"
fi
grepf "old: existing AGENTS.md kept in use, section appended" 'imark-aidlc' "$R/AGENTS.md"
grepf "old: AGENTS.md original kept"    'Existing agents file' "$R/AGENTS.md"
grepf "old: CLAUDE.md imports the existing AGENTS.md" '@AGENTS.md' "$R/CLAUDE.md"
sed -i.bak 's/^process_ba: on/process_ba: off/; s/^process_pm: on/process_pm: off/' "$R/aidlc.yaml" && rm -f "$R/aidlc.yaml.bak"
sh "$A" sync "$R" >/dev/null 2>&1
hasnt "old: sync drops BA workflows when BA is off" "$R/.aidlc/workflows/write-prd.md"
has   "old: sync keeps QA workflows" "$R/.aidlc/workflows/test-plan.md"

# ================================================================ 5. dry run writes nothing
R="$T/dry"; mkdir -p "$R"; git -C "$R" init -q
sh "$A" init "$R" --yes --dry-run >/dev/null 2>&1
[ ! -e "$R/aidlc.yaml" ] && [ ! -e "$R/.aidlc" ] && ok_ || no_ "dry run wrote files"

# ================================================================ 6. progress bar: a terminal only
# Output that is not a terminal (this test, a pipe, CI) carries no bar; AIDLC_PROGRESS=always
# draws it anyway, and it must never reach a generated file.
R="$T/prog"; mkdir -p "$R"; git -C "$R" init -q; echo '{"name":"p"}' > "$R/package.json"
out=$(sh "$A" init "$R" --yes --no-test --agents claude 2>&1)
case "$out" in *"%]"*|*"$(printf '\r')"*) no_ "progress: no bar when the output is not a terminal" ;; *) ok_ ;; esac
rm -rf "$R"; mkdir -p "$R"; git -C "$R" init -q; echo '{"name":"p"}' > "$R/package.json"
out=$(AIDLC_PROGRESS=always sh "$A" init "$R" --yes --no-test --agents claude,codex 2>&1)
case "$out" in *"[100%] [#########################] Files written"*) ok_ ;; *) no_ "progress: init ends at 100%" "$(printf '%s' "$out" | tr '\r' '\n' | grep -a '%\]' | tail -2)" ;; esac
case "$out" in *"agent hooks: codex"*) ok_ ;; *) no_ "progress: init names each step" ;; esac
case "$(printf '%s' "$out" | tr '\r' '\n' | grep -a -o '^\[ *[0-9]*%\]' | tr -d '[]% ' | awk 'p != "" && $1 < p { print "down" } { p = $1 }')" in
  "") ok_ ;; *) no_ "progress: the percentage never goes down" ;; esac
nogrep "progress: the bar never reaches a generated file" '%\] \[' "$R/aidlc.yaml"
nogrep "progress: the bar never reaches AGENTS.md" '%\] \[' "$R/AGENTS.md"
out=$(AIDLC_PROGRESS=always sh "$A" sync "$R" 2>&1)
case "$out" in *"[100%]"*"Engine refreshed"*) ok_ ;; *) no_ "progress: sync ends at 100%" ;; esac
out=$(AIDLC_PROGRESS=always sh "$A" join "$R" --no-test 2>&1)
case "$out" in *"[100%]"*"Joined"*) ok_ ;; *) no_ "progress: join ends at 100%" "$(printf '%s' "$out" | tail -3)" ;; esac

# ================================================================ 7. Antigravity CLI (Gemini CLI's successor)
R="$T/agy"; mkdir -p "$R"; git -C "$R" init -q; echo '{"name":"g"}' > "$R/package.json"
out=$(sh "$A" init "$R" --yes --agents antigravity --ci github --tracker github --connect mcp 2>&1)
case "$out" in *"Self-test passed."*) ok_ ;; *) no_ "antigravity: self-test passes" "$(printf '%s' "$out" | grep -E 'FAIL|Self-test' | head -5)" ;; esac
grepf  "antigravity: hooks file"              'aidlc-hook\.sh antigravity pre-edit' "$R/.agents/hooks.json"
grepf  "antigravity: native events"           '"PreInvocation"' "$R/.agents/hooks.json"
grepf  "antigravity: Antigravity tool names"  'write_file\|edit_file' "$R/.agents/hooks.json"
grepf  "antigravity: shell matcher"           '\^run_command\$' "$R/.agents/hooks.json"
grepf  "antigravity: MCP matcher"             'call_mcp_tool\|mcp_' "$R/.agents/hooks.json"
nogrep "antigravity: no hooks key at the top (never loaded there)" '^  "hooks"' "$R/.agents/hooks.json"
valid_json "antigravity: hooks.json is JSON"  "$R/.agents/hooks.json"
has    "antigravity: workflows as skills"     "$R/.agents/skills/write-story/SKILL.md"
grepf  "antigravity: skill names itself"      '^name: write-story$' "$R/.agents/skills/write-story/SKILL.md"
grepf  "antigravity: skill description quoted" '^description: ".+"$' "$R/.agents/skills/write-story/SKILL.md"
has    "antigravity: coding-discipline skill" "$R/.agents/skills/coding-discipline/SKILL.md"
grepf  "antigravity: MCP config"              '"serverUrl": "https://api.githubcopilot.com/mcp/"' "$R/.agents/mcp_config.json"
valid_json "antigravity: mcp_config.json is JSON" "$R/.agents/mcp_config.json"
hasnt  "antigravity: no Gemini settings"      "$R/.gemini/settings.json"
has    "antigravity: adapter vendored"        "$R/.aidlc/hooks/adapters/antigravity.sh"
out=$(sh "$A" doctor "$R" 2>&1)
case "$out" in *"antigravity: .agents/hooks.json"*) ok_ ;; *) no_ "antigravity: doctor checks the hooks file" "$(printf '%s' "$out" | grep -i antigravity | head -3)" ;; esac
P="$T/agy-policy"; sh "$A" policy "$P" --agents antigravity >/dev/null 2>&1
grepf  "antigravity: org policy hooks"        'aidlc-org-hook\.sh\\" antigravity pre-shell' "$P/antigravity/hooks.json"
valid_json "antigravity: org hooks.json is JSON" "$P/antigravity/hooks.json"

rm -rf "$T"
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
