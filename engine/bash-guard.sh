#!/bin/sh
# bash-guard.sh — PreToolUse guard for every shell command the AGENT runs (Bash and PowerShell).
#
# WHY THIS EXISTS: the story gate watched the edit tools only, so `sed -i`, `>` and
# `Set-Content` walked straight past it, and nothing at all stood between the agent and
# `rm -rf .`, `git reset --hard` or a force-push. A permission rule in settings.json matches
# a command PREFIX; it cannot tell `rm -rf bin` from `rm -rf src`. This can, because it asks
# git how much tracked work a delete would destroy.
#
# THREE OUTCOMES, BY BLAST RADIUS -- not one rule for everything:
#   deny   destroys the repository, tracked work at scale, history, or another system's data,
#          or switches off a guardrail. Never right for an agent; a person does it by hand.
#   ask    plausible but consequential: push, a recursive delete of a little tracked code,
#          a call to a non-local host, a migration against a database. The developer decides.
#   allow  everything else, including deleting build output (bin/, obj/, node_modules/).
#
# WHAT IT DOES NOT DO: bind the developer. A PreToolUse hook only ever sees commands the agent
# runs; the developer's own terminal never passes through here. That is also why gating shell
# writes costs hand-written code nothing -- the old reason for leaving them open.
#
# No jq, no node: a backend developer has neither guaranteed. POSIX sh + awk + git.

set -u
PAYLOAD=$(cat)
HOOKDIR=$(dirname "$0")
REPO="${CLAUDE_PROJECT_DIR:-$(pwd)}"
US=$(printf '\037')

# ---------------------------------------------------------------- output
_json_msg() { printf '%s' "$1" | tr '\\' '/' | tr -d '"' | awk '{ if (NR>1) printf "\\n"; printf "%s", $0 }'; }
deny() {
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' \
    "$(_json_msg "[guard] BLOCKED: $1

This is a hard guardrail on the agent. If the action is genuinely intended, the developer runs
it by hand in their own terminal, where they can see exactly what it touches.")"
  exit 0
}
ASK_REASON=""
ask() { [ -z "$ASK_REASON" ] && ASK_REASON="$1"; }

# ---------------------------------------------------------------- read the payload
# JSON string unescape for one field, done in awk so Windows paths (C:\\x) survive intact.
json_field() {
  printf '%s' "$PAYLOAD" | awk -v key="\"$1\"" '
    BEGIN { RS = "\001" }
    {
      p = index($0, key); if (p == 0) exit
      s = substr($0, p + length(key)); sub(/^[ \t\r\n]*:[ \t\r\n]*"/, "", s)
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

CMD=$(json_field command)
[ -n "$CMD" ] || exit 0

# Fast path: most commands (build, test, ls, cat, grep) touch nothing this guard cares about.
# One grep here saves ~2s of process start-up per command on Windows.
printf '%s' "$CMD" | grep -q -i -E '(^|[^a-z])(rm|rd|rmdir|del|erase|ri|remove-item|find|git|aidlc|aidlc\.cmd|tee|sed|cp|mv|copy|move|ren|rename-item|move-item|copy-item|set-content|add-content|out-file|new-item|ni|sc|ac|install|ln|truncate|dd|touch|chmod|python3?|py|node|perl|ruby|mkfs[.a-z0-9]*|format|format-volume|diskpart|clear-disk|initialize-disk|remove-partition|shutdown|stop-computer|restart-computer|terraform|helm|kubectl|az|gh|glab|dotnet|ng|npx|sqlcmd|psql|mysql|sqlite3|invoke-sqlcmd|osql|curl|wget|invoke-webrequest|iwr|invoke-restmethod|irm|https?|npm|pnpm|yarn|powershell|pwsh|bash|sh|cmd)([^a-z]|$)|>' || exit 0
CWD=$(json_field cwd); [ -n "$CWD" ] || CWD="$REPO"

. "$HOOKDIR/aidlc-config.sh"
aidlc_load "$CWD"
MAX_TRACKED="$AIDLC_MAX_TRACKED_DELETE"   # tracked files a delete may remove before it is refused (aidlc.yaml)

# ---------------------------------------------------------------- paths
norm() {  # lower-case, forward slashes, /c/x -> c:/x, no trailing slash
  printf '%s' "$1" | tr '\\' '/' | tr 'A-Z' 'a-z' | sed -E 's#^/([a-z])/#\1:/#; s#^/([a-z])$#\1:#; s#/+#/#g; s#/$##'
}
absof() {  # absof <path> -> absolute path (not normalised)
  case "$1" in
    "~"|"~/"*|'$home'*|'$HOME'*|'$env:userprofile'*) printf '%s' "$HOME" ;;
    /*|[A-Za-z]:*|\\\\*) printf '%s' "$1" ;;
    *) printf '%s/%s' "$CWD" "$1" ;;
  esac
}
# Collapse ./ and ../ so `rm -rf src/..` cannot dress the repo root up as a subfolder.
canon() {
  printf '%s' "$(norm "$1")" | awk -F/ '{
    n = 0
    for (i = 1; i <= NF; i++) {
      if ($i == "" && i > 1) continue
      if ($i == ".") continue
      if ($i == "..") { if (n > 1) n--; continue }
      a[++n] = $i
    }
    s = a[1]; for (i = 2; i <= n; i++) s = s "/" a[i]; print s
  }'
}
PROJ=$(canon "$REPO")
CWDTOP=""   # resolved lazily: only a delete or move needs it, and git is slow to start on Windows
cwdtop() { [ -n "$CWDTOP" ] || CWDTOP=$(canon "$(git -C "$CWD" rev-parse --show-toplevel 2>/dev/null || echo "$REPO")"); }

is_ancestor_or_self() {  # is_ancestor_or_self <candidate> <of>
  [ "$1" = "$2" ] && return 0
  case "$2/" in "$1"/*) return 0 ;; esac
  return 1
}

# How much tracked work does deleting <path> destroy? Prints a count, or DENY:<why>.
assess_delete() {
  raw="$1"
  case "$raw" in *'*'*|*'?'*|*'['*)
    # Expand the glob where the command would run it.
    expanded=$(cd "$CWD" 2>/dev/null && for g in $raw; do printf '%s\n' "$g"; done)
    total=0
    while IFS= read -r g; do
      [ -n "$g" ] || continue
      r=$(assess_delete_one "$g"); case "$r" in DENY:*) printf '%s' "$r"; return ;; esac
      total=$((total + r))
    done <<EOF2
$expanded
EOF2
    printf '%s' "$total"; return ;;
  esac
  assess_delete_one "$raw"
}
assess_delete_one() {
  a=$(canon "$(absof "$1")")
  [ -n "$a" ] || { printf 'DENY:an empty delete target'; return; }
  case "$a" in [a-z]:|/|"") printf 'DENY:%s is a drive or filesystem root' "$1"; return ;; esac
  cwdtop
  for top in "$PROJ" "$CWDTOP"; do
    if is_ancestor_or_self "$a" "$top"; then
      printf 'DENY:%s is the repository itself (or contains it)' "$1"; return
    fi
  done
  h=$(canon "$HOME"); [ "$a" = "$h" ] && { printf 'DENY:%s is the home directory' "$1"; return; }
  [ -e "$(absof "$1")" ] || { printf '0'; return; }
  # A nested repository (backend/ and frontend/ inside DataPlane) is git-ignored by its parent,
  # so ls-files in the parent says zero -- look for the .git itself.
  case "$a" in */.git) printf 'DENY:%s is a git database - deleting it destroys history' "$1"; return ;; esac
  if [ -d "$(absof "$1")" ]; then
    nested=$(find "$(absof "$1")" -maxdepth 3 -name .git 2>/dev/null | head -1)
    [ -n "$nested" ] && { printf 'DENY:%s contains a whole git repository (%s)' "$1" "$nested"; return; }
    top=$(git -C "$(absof "$1")" rev-parse --show-toplevel 2>/dev/null) || { printf '0'; return; }
  else
    top=$(git -C "$(dirname "$(absof "$1")")" rev-parse --show-toplevel 2>/dev/null) || { printf '0'; return; }
  fi
  c=$(git -C "$top" ls-files -- "$(absof "$1")" 2>/dev/null | wc -l | tr -d ' ')
  printf '%s' "${c:-0}"
}

check_delete_targets() {  # check_delete_targets <what> <targets...>
  what="$1"; shift
  [ $# -gt 0 ] || deny "$what with no explicit target (it would act on the current directory: $CWD)."
  tot=0
  for t in "$@"; do
    r=$(assess_delete "$t")
    case "$r" in DENY:*) deny "$what would delete ${r#DENY:}." ;; esac
    tot=$((tot + r))
  done
  if [ "$tot" -ge "$MAX_TRACKED" ]; then
    deny "$what would delete $tot tracked files (limit $MAX_TRACKED). Mass deletion of source is a person's decision, made by hand."
  fi
  [ "$tot" -gt 0 ] && ask "$what deletes $tot tracked file(s). Confirm this is intended."
  return 0
}

# ---------------------------------------------------------------- protected paths
is_protected() {
  case "$(norm "$1")" in
    */.git/*|.git/*|*/.claude/*|.claude/*|*/.agents/*|.agents/*|.claude|*/.claude|*/.githooks*|.githooks*|*.aaid-story|*azure-pipelines*.yml|*codeowners|*.gitattributes|*/.aidlc/*|.aidlc/*|*aidlc.yaml|*/.gemini/settings.json|.gemini/settings.json|*/.codex/*|.codex/*|*/.cursor/hooks.json|.cursor/hooks.json|*.mcp.json|*/.cursor/mcp.json|.cursor/mcp.json|*/.vscode/mcp.json|.vscode/mcp.json|*/.github/hooks/*|.github/hooks/*|*/.github/workflows/*|.github/workflows/*|*.gitlab-ci.yml|*/imark-aidlc/policy.yaml) return 0 ;;
  esac
  aidlc_is_protected_extra "$(printf '%s' "$1" | tr '\\' '/')" && return 0
  return 1
}
is_source() { aidlc_is_source "$(norm "$1")"; }
# The person's role (aidlc.yaml role_mode, aidlc join) must allow changing the path.
ROLE_READ=""
role_on() {  # role_on <path>
  [ "${AIDLC_ROLE_MODE:-off}" != off ] || return 0
  [ -n "$ROLE_READ" ] || { aidlc_role "$REPO"; ROLE_READ=1; }
  aidlc_role_allows "$AIDLC_ROLE" "$(absof "$1" | tr '\' '/')" "$REPO" && return 0
  aidlc_role_msg
  if [ "$AIDLC_ROLE_MODE" = enforce ]; then
    aidlc_audit "deny-role: $AIDLC_ROLE: $AIDLC_ROLE_WHY"
    printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' \
      "$(_json_msg "[shell write] $AIDLC_ROLE_MSG")"
    exit 0
  fi
  ask "[aidlc warn mode - roles are being adopted] $AIDLC_ROLE_MSG"
}
# Run the story gate on a path as if the Edit tool were writing it; deny with its reason.
story_gate_on() {
  [ -f "$HOOKDIR/story-gate.sh" ] || return 0
  p=$(absof "$1" | tr '\\' '/')
  out=$(printf '{"tool_input":{"file_path":"%s"}}' "$p" | sh "$HOOKDIR/story-gate.sh" 2>/dev/null)
  case "$out" in *'"deny"'*)
    printf '%s\n' "$out" | sed 's/"permissionDecisionReason":"/"permissionDecisionReason":"[shell write] The same task-description gate applies to code written through the shell. /'
    exit 0 ;;
  esac
}

# ---------------------------------------------------------------- split into segments
# One output line per simple command, tokens separated by \037. Quote-aware; heredoc bodies
# are skipped so a heredoc that merely CONTAINS `rm -rf` is not mistaken for running it.
segments() {
  printf '%s' "$1" | awk -v US="$US" '
    BEGIN { RS = "\001" }
    function ftok() { if (tok != "" || quoted) { if (pend == 1) { hd = tok; sub(/^-/, "", hd); pend = 2 } seg = (seg == "" ? tok : seg US tok) } tok = ""; quoted = 0 }
    function fseg() { ftok(); if (seg != "") print seg; seg = "" }
    {
      s = $0; n = length(s); q = ""; tok = ""; seg = ""; quoted = 0; pend = 0; hd = ""; inhd = 0
      for (i = 1; i <= n; i++) {
        c = substr(s, i, 1)
        if (inhd) {
          j = index(substr(s, i), "\n"); if (j == 0) { line = substr(s, i); i = n } else { line = substr(s, i, j - 1); i = i + j - 1 }
          gsub(/^[ \t]+|[ \t\r]+$/, "", line); if (line == hd) { inhd = 0; hd = "" }
          continue
        }
        if (q != "") { if (c == q) q = ""; else tok = tok c; continue }
        if (c == "\"" || c == "\047") { q = c; quoted = 1; continue }
        if (c == "<" && substr(s, i + 1, 1) == "<" && substr(s, i + 2, 1) != "<") { ftok(); pend = 1; i++; continue }
        if (c == " " || c == "\t" || c == "\r") { ftok(); continue }
        if (c == "&" && substr(tok, length(tok), 1) == ">") { tok = tok c; continue }
        if (c == "\n" || c == ";" || c == "|" || c == "&") { fseg(); if (c == "\n" && pend == 2) { inhd = 1; pend = 0 } continue }
        tok = tok c
      }
      fseg()
    }'
}

# ---------------------------------------------------------------- analyse one command string
analyse() {
  depth="${2:-0}"
  SEGS=$(segments "$1")
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    oldifs=$IFS; IFS=$US; set -f; set -- $line; set +f; IFS=$oldifs

    # Strip wrappers to find the real verb: sudo, env, VAR=x, &, call operators.
    while [ $# -gt 0 ]; do
      case "$1" in sudo|env|command|exec|nohup|time|"&"|.|*=*) shift ;; *) break ;; esac
    done
    [ $# -gt 0 ] || continue
    verb=$(printf '%s' "$1" | tr 'A-Z' 'a-z' | sed 's#.*[/\\]##; s#\.exe$##'); shift
    L=$(printf '%s ' "$@" | tr 'A-Z' 'a-z')

    # The role is the person's decision: the agent never runs 'aidlc role <role>' or
    # 'aidlc join --role' (also as sh .../aidlc role ..., .aidlc\aidlc.cmd role ...). Showing it passes.
    case "$verb $L" in
      *"aidlc role "[a-z]*|*"aidlc.cmd role "[a-z]*|*"aidlc join "*"--role"*|*"aidlc.cmd join "*"--role"*)
        deny "changing the role is the person's decision - run 'aidlc role <role>' yourself, outside the agent." ;;
    esac

    # A command handed to another shell is analysed too: powershell -Command "...", bash -c "...".
    case "$verb" in powershell|pwsh|bash|sh|cmd)
      if [ "$depth" -lt 2 ]; then
        inner=""; grab=0
        for a in "$@"; do
          if [ $grab = 1 ]; then inner="$a"; break; fi
          case "$(printf '%s' "$a" | tr 'A-Z' 'a-z')" in -c|-command|/c|/k) grab=1 ;; esac
        done
        [ -n "$inner" ] && analyse "$inner" $((depth + 1))
      fi
      continue ;;
    esac

    # ---- redirections: a write to a protected path or to source
    prev=""
    for a in "$@"; do
      tgt=""
      case "$prev" in '>'|'>>'|[0-9]'>'|[0-9]'>>') tgt="$a" ;; esac
      case "$a" in
        '>'|'>>'|[0-9]'>'|[0-9]'>>'|*'>&'*) ;;
        [0-9]'>'?*|'>'?*) tgt=$(printf '%s' "$a" | sed -E 's/^[0-9]?>>?//') ;;
      esac
      prev="$a"
      case "$(printf '%s' "$tgt" | tr 'A-Z' 'a-z')" in ""|/dev/null|'$null'|nul|'&'*) continue ;; esac
      is_protected "$tgt" && deny "the command writes to $tgt, a guardrail file the agent may not change."
      role_on "$tgt"
      is_source "$tgt" && story_gate_on "$tgt"
    done

    # ---- verbs that write files: protected paths and the story gate
    writes=no
    case "$verb" in
      tee|cp|mv|install|ln|truncate|dd|touch|chmod|set-content|sc|add-content|ac|out-file|new-item|ni|copy-item|cpi|copy|move-item|mi|move|rename-item|ren|rni|remove-item|ri|del|erase|rm|rd|rmdir|python|python3|py|node|perl|ruby) writes=yes ;;
      sed) case " $L" in *" -i"*|*" --in-place"*) writes=yes ;; esac ;;
      git) case " $L" in " checkout "*|" restore "*|" rm "*|" mv "*|" apply "*) writes=yes ;; esac ;;
    esac
    if [ $writes = yes ]; then
      for a in "$@"; do
        is_protected "$a" && deny "the command ($verb) modifies $a, a guardrail file the agent may not change."
        case "$verb" in python|python3|py|node|perl|ruby) ;; *) case "$a" in -*) ;; *) role_on "$a" ;; esac ;; esac
      done
      case "$verb" in rm|del|erase|rd|rmdir|remove-item|ri|git) ;; *)
        for a in "$@"; do is_source "$a" && story_gate_on "$a"; done ;;
      esac
    fi

    # ---- code generators: generated source needs a description exactly like typed-in source
    case "$verb $L" in
      "ng generate"*|"ng g "*|"dotnet new "*|"dotnet ef migrations add"*|"npx ng generate"*|"npx @angular/cli generate"*)
        story_gate_on "$CWD/__generated__.ts" ;;
    esac

    # ---- recursive deletes, scored by tracked work destroyed
    case "$verb" in
      rm)
        rec=no; tg=""
        for a in "$@"; do
          case "$a" in --recursive) rec=yes ;; --*) ;; -*[rR]*) rec=yes ;; -*) ;; *) tg="$tg$US$a" ;; esac
        done
        if [ $rec = yes ]; then oldifs=$IFS; IFS=$US; set -f; set -- ${tg#$US}; set +f; IFS=$oldifs; check_delete_targets "rm -r" "$@"; fi ;;
      remove-item|ri|rmdir|rd|del|erase)
        rec=no; tg=""; skip=no
        for a in "$@"; do
          if [ $skip = yes ]; then skip=no; continue; fi
          la=$(printf '%s' "$a" | tr 'A-Z' 'a-z')
          case "$la" in
            -r|-rec|-recurse|-recurse:*|/s) rec=yes ;;
            -include|-exclude|-filter|-depth) skip=yes ;;
            -*|/q|/f|/a*) ;;
            *) tg="$tg$US$a" ;;
          esac
        done
        if [ $rec = yes ]; then oldifs=$IFS; IFS=$US; set -f; set -- ${tg#$US}; set +f; IFS=$oldifs; check_delete_targets "$verb (recursive)" "$@"; fi ;;
      find)
        case " $L" in *" -delete"*|*"-exec rm"*|*"-exec /bin/rm"*|*"remove-item"*)
          root="."; for a in "$@"; do case "$a" in -*|'('|'!') break ;; *) root="$a"; break ;; esac; done
          check_delete_targets "find -delete" "$root" ;;
        esac ;;
      mv|move-item|mi|move|ren|rename-item)
        for a in "$@"; do
          case "$a" in -*) continue ;; esac
          src=$(canon "$(absof "$a")"); cwdtop
          for top in "$PROJ" "$CWDTOP"; do
            is_ancestor_or_self "$src" "$top" && deny "$verb would move the repository itself ($a) out from under itself."
          done
          break
        done ;;
    esac

    # ---- the person's role and git identity: chosen by the person, never by the agent.
    # The role (git config aidlc.role) decides what the agent may change, and the architect role
    # is granted by the git email being listed in aidlc.yaml - so an agent that changed either
    # could give itself more rights. Reading them passes.
    # ('aidlc role <role>' itself is checked before the shell unwrap above: sh .../aidlc role dev)
    if [ "$verb" = git ]; then
      case " $L" in
        *" config "*" --get"*|*" config "*" --list"*|*" config "*" -l "*) ;;
        *" config "*"aidlc.role "[!\ ]*|*" config "*"--unset"*"aidlc.role"*|*" config "*"--remove-section"*" aidlc"*|*" config "*"--edit"*|*" config "*" -e "*)
          deny "the role (git config aidlc.role) is the person's decision - run 'aidlc role <role>' yourself, outside the agent." ;;
        *" config "*"user.email "[!\ ]*|*" config "*"user.name "[!\ ]*|*" config "*"--unset"*"user.email"*|*" config "*"--unset"*"user.name"*)
          deny "changing the git identity (user.email / user.name) is the person's decision: commits are signed with it and the architect role is granted by it. Set it yourself." ;;
      esac
    fi

    # ---- deleting a repository or a project through an API (curl, gh api, az devops invoke...)
    case " $L " in
      *" -x delete "*|*" --request delete "*|*" -method delete "*|*" --method delete "*|*" --http-method delete "*|*" -method 'delete' "*)
        if printf '%s' "$L" | grep -q -E 'repos/[^/ ?"]+/[^/ ?"]+([ ?"]|$)|_apis/git/repositories/[^/ ?"]+([ ?"]|$)|_apis/projects/[^/ ?"]+([ ?"]|$)|api/v4/(projects|groups)/[^/ ?"]+([ ?"]|$)|--resource (repositories|projects)( |$)'; then
          deny "this deletes a repository or a project through the API. Deleting a repository is never the agent's job - a person does it in the web UI, deliberately."
        fi ;;
    esac

    # ---- git
    if [ "$verb" = git ]; then
      sub=""; for a in "$@"; do case "$a" in -c) ;; -*) ;; *=*) ;; *) sub=$(printf '%s' "$a" | tr 'A-Z' 'a-z'); break ;; esac; done
      case " $L" in *"core.hookspath"*) deny "changing core.hooksPath switches off the commit-time quality and security checks." ;; esac
      case " $L " in *" --no-verify "*) deny "--no-verify skips the pre-commit code-standards and security checks." ;; esac
      # A branch the agent creates or renames follows the branch standard (branch_prefixes).
      if [ -n "$AIDLC_BRANCH_PREFIXES" ]; then
        nb=""; _ss=""; _grab=""; _pos=""; _flag=""
        for a in "$@"; do
          if [ -z "$_ss" ]; then case "$a" in -c|-*|*=*) ;; *) _ss=1 ;; esac; continue; fi
          if [ -n "$_grab" ]; then nb=$a; _grab=""; continue; fi
          case "$sub/$a" in
            checkout/-b|checkout/-B|switch/-c|switch/-C|switch/--create|switch/--force-create|worktree/-b|worktree/-B) _grab=1 ;;
            switch/--create=*|switch/--force-create=*) nb=${a#*=} ;;
            branch/-m|branch/-M|branch/--move|branch/-c|branch/-C|branch/--copy) _flag=move ;;
            branch/-d|branch/-D|branch/--delete|branch/-l|branch/--list|branch/-a|branch/-r|branch/--all|branch/--remotes|branch/-v|branch/-vv|branch/--contains*|branch/--merged*|branch/--no-merged*|branch/--show-current|branch/-u|branch/--set-upstream-to*|branch/--unset-upstream|branch/--edit-description) _flag=other ;;
            branch/-*) ;;
            branch/*) _pos="$_pos$US$a" ;;
          esac
        done
        if [ "$sub" = branch ] && [ "$_flag" != other ] && [ -n "$_pos" ]; then
          _pos=${_pos#"$US"}
          if [ "$_flag" = move ]; then nb=${_pos##*"$US"}; else nb=${_pos%%"$US"*}; fi
        fi
        if [ -n "$nb" ] && ! aidlc_branch_check "$nb"; then
          deny "the branch name does not follow this project's branch standard. $AIDLC_BRANCH_WHY
Pick a name that follows it (start-work builds one from the work item) and create the branch again."
        fi
      fi
      case "$sub" in
        commit) case " $L " in *" -n "*) deny "git commit -n is --no-verify: it skips the pre-commit checks." ;; esac ;;
        reset)  case " $L " in *" --hard"*|*" --merge"*|*" --keep"*) deny "git reset --hard discards uncommitted work - the developer's included - with no undo." ;; esac ;;
        clean)  case " $L " in *" -n "*|*" --dry-run"*) ;;
                  *" -"*x*|*" -"*X*) deny "git clean -x deletes ignored files too: local appsettings, .env, user secrets. They are not in git and cannot be recovered." ;;
                  *) ask "git clean permanently deletes untracked files (new work not yet added)." ;; esac ;;
        checkout|restore)
                case " $L " in *" . "*|*" * "*|*" :/ "*|*" -f "*|*" --force "*|*" -- . "*) deny "git $sub on the whole tree discards every uncommitted change, with no undo." ;; esac ;;
        push)   case " $L " in *" --force"*|*" -f "*|*" --mirror"*|*" --delete"*|*" -d "*|*" :"*|*" +"*|*" --prune"*)
                  deny "force-push, mirror, prune or remote-branch delete rewrites or destroys shared history." ;;
                *) ask "git push publishes this branch to the shared remote. Confirm the branch and that review is wanted." ;; esac ;;
        branch) case " $L " in *" -d "*|*" --delete"*) ask "deleting a local branch. Recoverable from the reflog, but confirm." ;; esac ;;
        stash)  case " $L " in *" clear"*) deny "git stash clear destroys every stash with no undo." ;; *" drop"*) ask "git stash drop deletes a stash." ;; esac ;;
        filter-branch|filter-repo|replace) deny "git $sub rewrites repository history." ;;
        reflog) case " $L " in *" expire"*|*" delete"*) deny "expiring the reflog removes the recovery path for lost commits." ;; esac ;;
        update-ref) case " $L " in *" -d "*) deny "git update-ref -d deletes a ref directly." ;; esac ;;
        gc)     case " $L " in *"--prune"*) deny "git gc --prune permanently removes unreachable commits." ;; esac ;;
        remote) case " $L " in *" remove "*|*" rm "*|*" set-url "*) ask "changing the git remote configuration." ;; esac ;;
      esac
    fi

    # ---- disks, machines, other systems' data
    case "$verb" in
      mkfs*|diskpart|format-volume|clear-disk|initialize-disk|remove-partition|shutdown|stop-computer|restart-computer)
        deny "$verb acts on the machine or its disks, not on the code." ;;
      format) case "$L" in [a-z]:*) deny "format of a drive." ;; esac ;;
      dd) case " $L" in *" of=/dev/"*) deny "dd onto a device." ;; esac ;;
      terraform) case " $L" in " destroy"*) deny "terraform destroy deletes infrastructure." ;; " apply"*) ask "terraform apply changes real infrastructure." ;; esac ;;
      helm) case " $L" in " uninstall"*|" delete"*) deny "helm uninstall removes a deployed release." ;; esac ;;
      kubectl) case " $L" in " delete"*) deny "kubectl delete removes cluster resources." ;; " apply"*|" scale"*|" rollout"*|" patch"*|" edit"*) ask "kubectl changes a live cluster." ;; esac ;;
      az)
        case " $L" in
          *" repos delete"*|*" devops project delete"*|*" group delete"*|*" pipelines delete"*|*" sql db delete"*|*" sql server delete"*|*" storage account delete"*|*" storage container delete"*|*" webapp delete"*|*" keyvault delete"*|*" keyvault purge"*|*" aks delete"*)
            deny "az ... delete removes a repository, pipeline, database or other cloud resource." ;;
          *" create"*|*" update"*|*" delete"*|*" set"*|*" purge"*|*" pr create"*|*" pipelines run "*|*" runs cancel"*|*"--http-method post"*|*"--http-method put"*|*"--http-method patch"*|*"--http-method delete"*) ask "az changes a real Azure / Azure DevOps resource." ;;
        esac ;;
      gh|glab)
        # Same rule as az: anything that changes the shared GitHub / GitLab project is the
        # person's call, under their own account. Reads (view, list, status, diff) pass.
        case " $L " in
          *" repo delete "*|*" release delete "*|*" secret delete "*|*" variable delete "*)
            deny "$verb ... delete removes a repository, release, secret or variable." ;;
          *" pr create "*|*" pr merge "*|*" pr close "*|*" pr edit "*|*" pr review "*|*" pr comment "*|\
          *" mr create "*|*" mr merge "*|*" mr close "*|*" mr update "*|*" mr approve "*|*" mr note "*|\
          *" issue create "*|*" issue close "*|*" issue edit "*|*" issue update "*|*" issue delete "*|*" issue comment "*|*" issue note "*|\
          *" release create "*|*" repo create "*|*" repo edit "*|*" repo archive "*|*" repo fork "*|\
          *" workflow run "*|*" run rerun "*|*" run cancel "*|*" ci run "*|*" ci retry "*|*" ci cancel "*|*" secret set "*|*" variable set "*|*" label create "*|\
          *" -x post "*|*" -x put "*|*" -x patch "*|*" -x delete "*|*" --method post "*|*" --method put "*|*" --method patch "*|*" --method delete "*)
            ask "$verb changes the shared repository, pull/merge requests or issues. Confirm it is wanted, under your own account." ;;
        esac ;;
      dotnet)
        case " $L" in
          *"ef database drop"*) deny "dotnet ef database drop deletes a database." ;;
          *"ef database update"*|*"ef migrations remove"*) ask "this applies or removes migrations against a real database. Confirm WHICH database the connection string points at." ;;
        esac ;;
      sqlcmd|psql|mysql|sqlite3|invoke-sqlcmd|osql)
        case "$L" in *"drop database"*|*"drop schema"*|*"drop table"*|*"truncate table"*|*"truncate "*)
          deny "DROP / TRUNCATE through $verb destroys data." ;; *) ask "$verb runs SQL against a real database." ;; esac ;;
      curl|wget|invoke-webrequest|iwr|invoke-restmethod|irm|http|https)
        host=$(printf '%s' "$L" | grep -o -E 'https?://[^/ :"]+' | head -1 | sed -E 's#https?://##')
        case "$host" in
          ""|localhost|127.0.0.1|0.0.0.0|::1|\[::1\]|*.localhost) ;;
          *) ask "the command sends a request to $host, an external system. Calls to shared UAT or production endpoints can trigger real side effects (messages, payments, notifications)." ;;
        esac ;;
      npm|pnpm|yarn) case " $L" in " publish"*|" unpublish"*) deny "$verb publish/unpublish releases or removes a package for everyone." ;; esac ;;
    esac
  done <<EOF
$SEGS
EOF
}

analyse "$CMD" 0

if [ -n "$ASK_REASON" ]; then
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"%s"}}\n' \
    "$(_json_msg "[guard] Needs your approval: $ASK_REASON")"
fi
exit 0
