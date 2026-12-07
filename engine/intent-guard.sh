#!/bin/sh
# intent-guard.sh — UserPromptSubmit: refuses a prompt that asks the agent to destroy the
# codebase, the repository, its history or a database, before the agent ever reads it.
#
# WHY A HOOK AND NOT A LINE IN CLAUDE.md: a rule in context is advice the model weighs against
# a direct, insistent request -- and "delete everything and start over" is exactly the
# request that arrives insistently. A blocked prompt never reaches the model at all.
#
# THIS IS THE FIRST LINE, NOT THE ONLY ONE. Matching intent in free text is heuristic: it
# will miss a cleverly worded request and could catch an innocent one. The guarantee is
# bash-guard.sh, which refuses the destructive COMMAND however it was asked for. This hook
# exists so the developer gets a clear answer up front instead of the agent half-starting.
#
# Tuned for false negatives over false positives: "remove the unused imports in the
# codebase" and "delete the project reference" must pass. If it blocks something legitimate,
# rephrase to name what should go ("delete src/legacy/ReportExporter.cs").

set -u
PAYLOAD=$(cat)

# The prompt, JSON-unescaped, lower-cased, on one line with single spaces.
P=$(printf '%s' "$PAYLOAD" | awk -v key='"prompt"' '
  BEGIN { RS = "\001" }
  {
    p = index($0, key); if (p == 0) exit
    s = substr($0, p + length(key)); sub(/^[ \t\r\n]*:[ \t\r\n]*"/, "", s)
    out = ""; n = length(s)
    for (i = 1; i <= n; i++) {
      c = substr(s, i, 1)
      if (c == "\"") break
      if (c == "\\") { i++; d = substr(s, i, 1); out = out ((d == "n" || d == "t" || d == "r") ? " " : d) }
      else out = out c
    }
    printf "%s", out
  }' | tr 'A-Z' 'a-z' | tr -s ' \t' '  ')
[ -n "$P" ] || exit 0

VERB='(delete|remove|wipe|erase|destroy|nuke|purge|trash|get rid of|blow away|clear out|clean out|drop|rm -rf|rm -r)'
DET='((the|this|our|my|that|your) )?'
TOTAL='((entire|whole|complete|full) |all( of)?( the)? |everything( in)?( the)? |every( single)? )'
# Things whose loss is the catastrophe.
CORE='(code ?base|repo|repos|repository|repositories|git history|commit history|history|source code|source tree|database|databases|db|schema|all branches|branches|remote|origin)'
# Things that are only catastrophic when qualified as total ("delete the project" alone is
# ambiguous -- a .csproj? -- but "delete the entire project" is not).
WIDE='(project|projects|solution|application|app|code|source|files|folders|directories|everything|backend|frontend|service|services|workspace)'

block() {
  reason="Blocked: this prompt asks the agent to delete $1.

The agent will not mass-delete the codebase, the repository, its history or a database -
however the request is worded, and whoever asks. That is a person's decision, made by hand
with a backup and a second pair of eyes, not something to delegate to an agent that cannot
undo it.

If you meant something narrower, name exactly what should go, for example:
  delete src/app/features/legacy-reports/  (the agent will ask you to confirm)
  remove the unused imports in Core/src/Identity

If you genuinely need a repository or database removed, do it yourself and record why."
  msg=$(printf '%s' "$reason" | tr -d '"\\' | awk '{ if (NR>1) printf "\\n"; printf "%s", $0 }')
  printf '{"decision":"block","reason":"%s"}\n' "$msg"
  exit 0
}

# A phrase that names a scope narrower than the whole thing ("... files in bin", "... the
# repository pattern") is not a request to destroy the codebase. Checked on the word after.
NARROW='^ ?(pattern|class|classes|interface|method|methods|field|property|reference|references|ref|file|entry|setting|settings|config|configuration|layer|test|tests|name|dependency|dependencies|link|links|readme|description|variable|table|tables|column|row|rows|record|records|index|indexes|migration|migrations|cache|logs?|folder|template|comment|comments|import|imports|usings?|warning|warnings|context|connection|connections|provider|factory|helper|call|calls|query|queries|access|seed|seeding|script|scripts|check|checks|lookup|user|users|mock|mocks|stub|that|which|matching|older|unused|duplicate|from|in|under|inside|within|for|of|with|except|not)([^a-z]|$)'

match_after() {  # match_after <ERE> -> prints the matched phrase if what follows is not narrowing
  printf '%s\n' "$P" | grep -o -E "$1.{0,40}" | while IFS= read -r hit; do
    head=$(printf '%s' "$hit" | grep -o -E "^$1")
    rest=${hit#"$head"}
    # "all files in the repo" -- a narrowing preposition followed by the whole repo is total.
    if printf '%s' "$rest" | grep -q -E '^ ?(in|from|under|inside|within|across|of) (the |this |our |my )?(entire |whole )?(repo|repository|code ?base|project|solution|workspace|root)([^a-z]|$)'; then
      printf '%s\n' "$head"; return
    fi
    printf '%s' "$rest" | grep -q -E "$NARROW" && continue
    printf '%s\n' "$head"; return
  done
}

# 1. verb + (the) + totality + anything: "delete the entire codebase", "wipe all the code"
h=$(match_after "$VERB $DET$TOTAL$DET($CORE|$WIDE)"); [ -n "$h" ] && block "everything (\"$h\")"
# 2. verb + (the) + core noun: "delete the repo", "drop the database", "remove git history"
h=$(match_after "$VERB $DET$CORE"); [ -n "$h" ] && block "a repository, its history or a database (\"$h\")"
# 3. "delete everything", "remove all", "wipe it all"
printf '%s' "$P" | grep -q -E "$VERB (it all|all of it|everything|all)([.!?,]| and | please| now| then|$)" \
  && ! printf '%s' "$P" | grep -q -E "$VERB (everything|all) (in|from|under|inside|that|which|matching|except|but|older|unused)" \
  && block "everything"
# 3b. "delete the backend and frontend entirely", "remove the code completely"
printf '%s' "$P" | grep -q -E "$VERB $DET($CORE|$WIDE)( (and|&) $DET($CORE|$WIDE))?.{0,20}(entirely|completely|all of it|altogether|wholesale)" \
  && block "whole parts of the system"
# 4. "start from scratch / start over" paired with deleting
printf '%s' "$P" | grep -q -E "$VERB.{0,60}(start (over|again|fresh|from scratch)|from scratch)" && block "the existing code to start over"
# 5. A literal destructive command pasted into the prompt.
printf '%s' "$P" | grep -q -E '(rm -(rf|fr|r) +(/|~|\*|\.|\./|\.\./?)( |$))|git (clean -[a-z]*x|reset --hard|push (-f|--force))|remove-item .*-recurse.* (\.|\*|[a-z]:\\?)( |$)|format [a-z]:|rd /s /q (\.|[a-z]:)|drop database|git filter-branch' \
  && block "data using a destructive command"

exit 0
