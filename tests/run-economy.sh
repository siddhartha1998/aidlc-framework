#!/bin/sh
# run-economy.sh — token economy and agent skills: the prompt guidance in full once per session
# and then compact, relative paths, context_mode; the code map; the coding-discipline skill per
# agent, protected from the agent, kept and added by sync.
# usage: run-economy.sh <framework-root>
set -u
# Never touch this PC's real PATH, shell startup files or user variables from a test.
export AIDLC_NO_PATH=1 AIDLC_PATH_WINDOWS=no
FW=$(cd "$1" && pwd); A="$FW/bin/aidlc"
T=$(mktemp -d 2>/dev/null || echo "${TMPDIR:-/tmp}/aidlc-economy-$$"); mkdir -p "$T"
pass=0; fail=0
check() {  # check <name> <pattern | !pattern> <output>
  case "$2" in
    !*) if printf '%s' "$3" | grep -q -E -- "${2#!}"; then fail=$((fail+1)); echo "FAIL [$1] should not match /${2#!}/ :: $(printf '%s' "$3" | tr '\n' '|' | cut -c1-300)"; else pass=$((pass+1)); fi ;;
    *)  if printf '%s' "$3" | grep -q -E -- "$2"; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL [$1] want /$2/ :: $(printf '%s' "$3" | tr '\n' '|' | cut -c1-300)"; fi ;;
  esac
}
has()   { if [ -e "$2" ]; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL [$1] missing ${2#$T/}"; fi; }
hasnt() { if [ -e "$2" ]; then fail=$((fail+1)); echo "FAIL [$1] should not exist: ${2#$T/}"; else pass=$((pass+1)); fi; }
N=0
prompt() {  # prompt <session> : the claude prompt hook's answer; each call a new prompt text
  N=$((N + 1)); rm -rf "$R/.git/aidlc-dedupe"
  printf '%s' "{\"session_id\":\"$1\",\"cwd\":\"$R\",\"prompt\":\"add the login page, take $N\"}" | CLAUDE_PROJECT_DIR="$R" sh "$R/.aidlc/hooks/aidlc-hook.sh" claude prompt 2>&1
}

# ================================================================ init: skills, code map, settings
R="$T/app"; mkdir -p "$R"; git -C "$R" init -q; echo '{"name":"app"}' > "$R/package.json"
sh "$A" init "$R" --yes --no-test --agents claude,codex,copilot --ci none >/dev/null 2>&1
has   "skill for claude"            "$R/.claude/skills/coding-discipline/SKILL.md"
has   "skill for codex/copilot"     "$R/.agents/skills/coding-discipline/SKILL.md"
S=$(cat "$R/.agents/skills/coding-discipline/SKILL.md" 2>/dev/null)
check "skill: name in front matter"        "^name: coding-discipline$" "$S"
check "skill: description in front matter" "^description: .+" "$S"
check "skill: credits its source"          "andrej-karpathy-skills" "$S"
check "aidlc.yaml: codemap_file"           "^codemap_file: docs/codemap.md" "$(cat "$R/aidlc.yaml")"
check "aidlc.yaml: context_mode compact"   "^context_mode: compact" "$(cat "$R/aidlc.yaml")"
check "AGENTS.md: coding rules"            "coding-discipline" "$(cat "$R/AGENTS.md")"
check "AGENTS.md: read the code map first" "<codemap_file>" "$(cat "$R/AGENTS.md")"
has   "map-codebase workflow vendored"     "$R/.aidlc/workflows/map-codebase.md"
has   "map-codebase as a claude command"   "$R/.claude/commands/map-codebase.md"
check "document-change keeps the map current" "codemap_file" "$(cat "$R/.aidlc/workflows/document-change.md")"

C="$T/claude-only"; mkdir -p "$C"; git -C "$C" init -q
sh "$A" init "$C" --yes --no-test --agents claude --ci none >/dev/null 2>&1
has   "claude only: .claude/skills"        "$C/.claude/skills/coding-discipline/SKILL.md"
hasnt "claude only: no .agents/skills"     "$C/.agents"
X="$T/codex-only"; mkdir -p "$X"; git -C "$X" init -q
sh "$A" init "$X" --yes --no-test --agents codex --ci none >/dev/null 2>&1
has   "codex only: .agents/skills"         "$X/.agents/skills/coding-discipline/SKILL.md"
hasnt "codex only: no .claude/skills"      "$X/.claude/skills"

# ================================================================ the agent may not rewrite its skills
out=$(printf '%s' "{\"session_id\":\"e\",\"cwd\":\"$R\",\"tool_input\":{\"file_path\":\"$R/.agents/skills/coding-discipline/SKILL.md\"}}" | CLAUDE_PROJECT_DIR="$R" sh "$R/.aidlc/hooks/aidlc-hook.sh" claude pre-edit 2>&1)
check "edit to .agents/skills is refused"  '"deny"' "$out"
out=$(printf '%s' "{\"session_id\":\"e\",\"cwd\":\"$R\",\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"echo x > .agents/skills/coding-discipline/SKILL.md\"}}" | CLAUDE_PROJECT_DIR="$R" sh "$R/.aidlc/hooks/aidlc-hook.sh" claude pre-shell 2>&1)
check "shell write to .agents/skills is refused" '"deny"' "$out"

# ================================================================ sync keeps edited skills, adds missing ones
echo "team note" >> "$R/.agents/skills/coding-discipline/SKILL.md"
rm -rf "$R/.claude/skills"
sh "$A" sync "$R" >/dev/null 2>&1
check "sync keeps the team's edit"         "team note" "$(cat "$R/.agents/skills/coding-discipline/SKILL.md")"
has   "sync adds a missing skill"          "$R/.claude/skills/coding-discipline/SKILL.md"

# ================================================================ prompt guidance: full once, then compact
git -C "$R" checkout -q -b feat/12345-login
rm -rf "$R/.git/aidlc-cache"
p1=$(prompt s1); p2=$(prompt s1); p3=$(prompt s1)
check "prompt 1: the issue gate in full"   "Drafting it for them" "$p1$p2"
check "paths are relative to the project"  "Expected docs/work/12345/story.md" "$p1"
check "no absolute project path"           "!$R/docs" "$p1$p2$p3"
check "repeat: compact"                    "Unchanged since earlier in this session" "$p3"
check "repeat: keeps the gate's headline"  "\[issue gate\] ISSUE TYPE: Story 12345" "$p3"
check "repeat: keeps the next steps"       "/write-story" "$p3"
check "repeat: drops the full text"        "!Drafting it for them" "$p3"
[ ${#p3} -lt ${#p2} ] && pass=$((pass+1)) || { fail=$((fail+1)); echo "FAIL [repeat is shorter] ${#p3} >= ${#p2}"; }
check "new session: in full again"         "Drafting it for them" "$(prompt s2)"
i=0; while [ $i -lt 7 ]; do prompt s1 >/dev/null; i=$((i + 1)); done
check "the 9th repeat: in full again"      "Drafting it for them" "$(prompt s1)"
touch "$R/src.ts"; mkdir -p "$R/docs/work/12345"; printf '# Story\n' > "$R/docs/work/12345/story.md"
check "changed state: in full again"       "!Unchanged since earlier" "$(prompt s1)"

sed -i.bak 's/^context_mode: .*/context_mode: full/' "$R/aidlc.yaml" && rm -f "$R/aidlc.yaml.bak"
rm -rf "$R/.git/aidlc-cache"; prompt s3 >/dev/null; prompt s3 >/dev/null
check "context_mode full: never compact"   "!Unchanged since earlier" "$(prompt s3)"

rm -rf "$T"
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
