#!/bin/sh
# code-standard.sh — the CODE standard (format + lint + dependency scan), for every language,
# run at the same fixed points as the security standard:
#
#   2. end of the agent's turn   quality-gate.sh      code-standard.sh --files <edited files>
#   3. commit                    .githooks/pre-commit code-standard.sh --staged
#   4. pull request              CI                   code-standard.sh --diff origin/<target>; --deps
#
# What "the standard" is for a language lives in a stack conf (stacks/<name>/stack.conf, vendored to
# .aidlc/stacks/ by aidlc init) - never in this script. See stacks/README.md for the format.
#
#   code-standard.sh --files f...      check these files
#   code-standard.sh --staged          check the files staged for commit
#   code-standard.sh --diff <ref>      check the files changed since <ref> (merge-base)
#   code-standard.sh --deps            run each active stack's dependency vulnerability scan
#   code-standard.sh --fix [--files f... | --staged | --diff <ref>]   apply the formatters instead
#   code-standard.sh --list-stacks     active stacks, their roots and detected frameworks
#   code-standard.sh --stack-confs     paths of the active stack confs (used by security-check.sh)
#   [--repo <dir>]                     repository to work in (default: the one holding the cwd)
#
# Tools that are not installed are skipped with a note: a hook never installs anything from the
# network, and a missing formatter on one laptop is not worth blocking a developer over - CI,
# where the tools are installed, is the binding check.
#
# Exit: 0 = clean (or nothing to check), 1 = violations / failed scan, 2 = usage.
# POSIX sh + git + awk/sed/grep. Process count is kept low on purpose: on Windows every
# process start costs ~50-100 ms, and this runs inside agent hooks.

set -u
HOOKDIR=$(cd "$(dirname "$0")" && pwd)
OIFS=$IFS
NL='
'
TAB=$(printf '\t')

MODE=""; FIX=no; REPO=""; BASE=""; FILES_IN=""
while [ $# -gt 0 ]; do
  case "$1" in
    --files)  MODE=files; shift
              while [ $# -gt 0 ]; do case "$1" in --*) break ;; esac; FILES_IN="$FILES_IN$1$NL"; shift; done ;;
    --staged) MODE=staged; shift ;;
    --diff)   MODE=diff; BASE="${2:-}"; [ -n "$BASE" ] || { echo "usage: code-standard.sh --diff <ref>" >&2; exit 2; }; shift 2 ;;
    --deps)   MODE=deps; shift ;;
    --fix)    FIX=yes; shift ;;
    --list-stacks) MODE=list; shift ;;
    --stack-confs) MODE=confs; shift ;;
    --repo)   REPO="${2:-}"; shift 2 ;;
    -h|--help) sed -n '2,26p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "code-standard: unknown argument $1" >&2; exit 2 ;;
  esac
done
[ "$FIX" = yes ] && [ -z "$MODE" ] && MODE=worktree
[ -n "$MODE" ] || { sed -n '12,19p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }

if [ -n "$REPO" ]; then REPO=$(git -C "$REPO" rev-parse --show-toplevel 2>/dev/null || (cd "$REPO" && pwd))
else REPO=$(git rev-parse --show-toplevel 2>/dev/null || pwd); fi
cd "$REPO" || exit 2
REPO=$(pwd)

# ---------------------------------------------------------------- awk library
# glob(p): basename glob -> anchored ERE, built char by char (no escape-sequence portability issues).
AWKLIB='
function glob(p,   i, c, r) {
  r = ""
  for (i = 1; i <= length(p); i++) {
    c = substr(p, i, 1)
    if (c == "*") r = r ".*"; else if (c == "?") r = r "."
    else if (c ~ /[A-Za-z0-9_-]/) r = r c
    else if (c == "^" || c == "\\" || c == "]") r = r "\\" c
    else r = r "[" c "]"
  }
  return "^" r "$"
}
function globs(list,   n, a, i, r) { n = split(list, a, " "); r = ""; for (i = 1; i <= n; i++) r = r (r ? "|" : "") "(" glob(a[i]) ")"; return r }
'

# conf_load <conf> : sets C_<key> for every single-valued key (first occurrence wins). One process.
CKEYS="name detect frameworks extensions test_globs build_cmd test_cmd format_check format_fix lint_cmd tool_probe dep_scan standard_files format_extensions lint_extensions violation_exit"
conf_load() {
  for k in $CKEYS; do eval "C_$k=''"; done
  eval "$(awk '
    /^[a-z_]+:/ {
      k = $0; sub(/:.*/, "", k); if (k == "security_rules" || (k in seen)) next; seen[k] = 1
      v = substr($0, length(k) + 2); sub(/^[ \t]+/, "", v); sub(/[ \t\r]+$/, "", v)
      gsub(/\047/, "\047\\\047\047", v)
      printf "C_%s=\047%s\047\n", k, v
    }' "$1")"
}

# Stack ROOT markers: detect patterns that are not themselves source files (java detects *.java
# but must not make every source folder a root).
markers() {  # markers : from loaded C_detect / C_extensions, no processes
  out=""; set -f
  for p in $C_detect; do
    case "$p" in \*.*) case " $C_extensions " in *" ${p#\*.} "*) continue ;; esac ;; esac
    out="$out $p"
  done
  set +f; printf '%s' "${out# }"
}

ALLFILES=""
all_files() {  # tracked + new unignored files, minus third-party / build trees. Once.
  [ -n "$ALLFILES" ] && return 0
  if git rev-parse --git-dir >/dev/null 2>&1; then
    ALLFILES=$({ git ls-files; git ls-files --others --exclude-standard; } 2>/dev/null \
      | grep -v -E '(^|/)(node_modules|vendor|bin|obj|dist|build|target|\.git|\.venv|venv|Pods)/' | sort -u)
  else
    ALLFILES=$(find . -maxdepth 5 -type f 2>/dev/null | sed 's#^\./##' \
      | grep -v -E '(^|/)(node_modules|vendor|bin|obj|dist|build|target|\.git|\.venv|venv|Pods)/')
  fi
  [ -n "$ALLFILES" ] || ALLFILES=" "
}

REGISTRY=""   # the framework's stack registry: stacks/<name>/stack.conf (used when nothing is vendored)
for d in "$HOOKDIR/../stacks"; do
  if ls "$d"/*/stack.conf >/dev/null 2>&1; then REGISTRY=$(cd "$d" && pwd); break; fi
done

# Active stack confs: the vendored, chosen set in .aidlc/stacks; else detected from the registry
# (one awk over every conf and every basename), with generic as the fallback.
active_confs() {
  if ls "$REPO/.aidlc/stacks/"*.conf >/dev/null 2>&1; then ls "$REPO/.aidlc/stacks/"*.conf; return; fi
  [ -n "$REGISTRY" ] || return 0
  all_files
  hit=$(printf '%s\n' "$ALLFILES" | awk "$AWKLIB"'
    FNR == 1 && FILENAME != "-" { conf = FILENAME }
    FILENAME != "-" && /^detect:/ { v = $0; sub(/^detect:[ \t]*/, "", v); sub(/[ \t\r]+$/, "", v); if (v != "") re[conf] = globs(v); next }
    FILENAME != "-" { next }
    { n = split($0, a, "/"); b = a[n]; for (c in re) if (!(c in found) && b ~ re[c]) found[c] = 1 }
    END { for (c in found) print c }' "$REGISTRY"/*/stack.conf - | sort)
  if [ -n "$hit" ]; then printf '%s\n' "$hit"; elif [ -f "$REGISTRY/generic/stack.conf" ]; then printf '%s\n' "$REGISTRY/generic/stack.conf"; fi
}

marker_dirs() {  # marker_dirs : dirs (repo-relative, "." = root) holding a marker of the loaded conf
  m=$(markers); [ -n "$m" ] || { echo .; return; }
  all_files
  printf '%s\n' "$ALLFILES" | awk -v list="$m" "$AWKLIB"'
    BEGIN { re = globs(list) }
    { n = split($0, a, "/"); if (a[n] ~ re) { if (n == 1) print "."; else { d = $0; sub("/[^/]*$", "", d); print d } } }
    END { if (!NR) print "." }' | sort -u | awk 'NF' | { r=$(cat); [ -n "$r" ] && printf "%s\n" "$r" || echo .; }
}

ROOT_V=""
stack_root() {  # stack_root <rel-dir> <markers> : sets ROOT_V, no processes
  _sd="$1"; ROOT_V=.
  [ -n "$2" ] || return 0
  while :; do
    set -f
    for _sp in $2; do
      set +f
      # shellcheck disable=SC2086
      set -- "$_sd" "$2" "$_sd"/$_sp
      [ -e "$3" ] && { ROOT_V="$_sd"; return 0; }
      set -f
    done
    set +f
    [ "$_sd" = . ] && return 0
    case "$_sd" in */*) _sd=${_sd%/*} ;; *) _sd=. ;; esac
  done
}

frameworks_of() {  # frameworks_of <root> : for the loaded conf
  out=""; m=$(markers)
  set -f
  for fw in $C_frameworks; do
    id=${fw%%=*}; v=${fw#*=}
    case "$v" in
      @*) for p in $m; do
            set +f
            for f in "$1"/$p; do [ -f "$f" ] && grep -q -F -- "${v#@}" "$f" 2>/dev/null && { out="$out $id"; break 2; }; done
            set -f
          done ;;
      *)  all_files; case "$NL$ALLFILES$NL" in *"/$v$NL"*|*"$NL$v$NL"*) out="$out $id" ;; esac ;;
    esac
  done
  set +f; printf '%s' "${out# }"
}

# ---------------------------------------------------------------- simple modes
case "$MODE" in
  confs) active_confs; exit 0 ;;
  list)
    CONFS=$(active_confs); IFS=$NL
    for c in $CONFS; do IFS=$OIFS
      conf_load "$c"
      roots=$(marker_dirs | head -8 | tr '\n' ' ')
      fws=""; for r in $roots; do fws="$fws $(frameworks_of "$r")"; done
      fws=$(printf '%s\n' $fws | sort -u | tr '\n' ' ')
      printf '%-8s roots: %s frameworks: %s\n' "$C_name" "$roots" "${fws:--}"
    done; IFS=$OIFS
    exit 0 ;;
esac

# ---------------------------------------------------------------- running a stack command
NOTES=""; VIOL=0; CHECKED=0; OUTPUT=""
note() { NOTES="$NOTES  [skip] $1$NL"; }
report() { OUTPUT="$OUTPUT$1$NL"; }

first_word() { set -f; set -- $1; set +f; printf '%s' "${1:-}"; }
available() {  # available <word> <rootdir>
  case "$1" in
    ""|if|test|\[|\{|\(|cd|case|for|while|sh|bash|exit) return 0 ;;
    */*) [ -x "$2/$1" ] ;;
    *) command -v "$1" >/dev/null 2>&1 ;;
  esac
}
quote_files() { for f in "$@"; do case "$f" in *\'*) f=$(printf '%s' "$f" | sed "s/'/'\\\\''/g") ;; esac; printf "'%s' " "$f"; done; }
subst_files() {  # subst_files <cmd> <quoted-list>
  c="$1"
  while :; do case "$c" in *"{files}"*) c="${c%%\{files\}*}$2${c#*\{files\}}" ;; *) break ;; esac; done
  printf '%s' "$c"
}
in_list() { case " $2 " in *" $1 "*) return 0 ;; esac; return 1; }

run_stack_cmd() {  # run_stack_cmd <stack> <label> <cmd> <root> <violation_exit> <file...>
  st=$1; label=$2; cmd=$3; root=$4; vex=$5; shift 5
  w=$(first_word "$cmd")
  if ! available "$w" "$REPO/$root"; then note "$st $label ($root): '$w' is not installed - not checked here; CI checks it"; return 0; fi
  full=$(subst_files "$cmd" "$(quote_files "$@")")
  res=$(cd "$REPO/$root" && sh -c "$full" 2>&1); rc=$?
  [ $rc -eq 0 ] && return 0
  if [ -n "$vex" ] && ! in_list "$rc" "$vex"; then
    note "$st $label ($root): could not run (exit $rc) - not blocking; CI checks it. $(printf '%s' "$res" | tail -2 | tr '\n' ' ' | cut -c1-200)"
    return 0
  fi
  VIOL=$((VIOL + 1))
  report "[code-standard] FAIL $st $label ($root):"
  report "$(printf '%s\n' "$res" | grep -v '^[[:space:]]*$' | head -20 | sed 's/^/    /')"
  if [ "$label" = format ] && [ -n "$C_format_fix" ]; then
    report "    Fix: $([ "$root" = . ] || printf 'cd %s && ' "$root")$(subst_files "$C_format_fix" "$(quote_files "$@")")"
  elif [ "$label" = lint ]; then
    report "    Fix the findings above (a deliberate exception needs the linter's own suppression comment, with a reason)."
  fi
}

# ---------------------------------------------------------------- dependency scan
if [ "$MODE" = deps ]; then
  ran=0
  CONFS=$(active_confs); IFS=$NL
  for c in $CONFS; do IFS=$OIFS
    conf_load "$c"; [ -n "$C_dep_scan" ] || continue
    ROOTS=$(marker_dirs); IFS=$NL
    for r in $ROOTS; do IFS=$OIFS
      ran=$((ran + 1))
      echo "[code-standard] dependency scan: $C_name ($r)"
      run_stack_cmd "$C_name" "dependency scan" "$C_dep_scan" "$r" ""
    done; IFS=$OIFS
  done; IFS=$OIFS
  [ -n "$OUTPUT" ] && printf '%s' "$OUTPUT"
  [ -n "$NOTES" ] && printf '%s' "$NOTES"
  echo "code-standard: $ran dependency scan(s), $VIOL failed (high/critical findings, or the scan itself failed)."
  [ "$VIOL" -eq 0 ]; exit $?
fi

# ---------------------------------------------------------------- which files
case "$MODE" in
  files)    LIST="$FILES_IN" ;;
  staged)   LIST=$(git diff --cached --name-only --diff-filter=ACM 2>/dev/null) ;;
  diff)     LIST=$(git diff --name-only --diff-filter=ACM "$BASE"...HEAD 2>/dev/null) ;;
  worktree) LIST=$({ git diff --name-only --diff-filter=ACM; git diff --cached --name-only --diff-filter=ACM; git ls-files --others --exclude-standard; } 2>/dev/null | sort -u) ;;
esac

# Repo-relative with forward slashes. Absolute paths in any Windows form (D:/x, d:\x, /d/x) are
# matched against the repo case-insensitively; anything outside the repo is dropped.
GITTOP=$(git rev-parse --show-toplevel 2>/dev/null || printf '%s' "$REPO")
FILES=$(printf '%s\n' "$LIST" | awk -v r1="$REPO" -v r2="$GITTOP" '
  function norm(p) { gsub(/\\/, "/", p); p = tolower(p); if (p ~ /^[a-z]:\//) p = "/" substr(p, 1, 1) substr(p, 3); return p }
  BEGIN { a = norm(r1) "/"; b = norm(r2) "/" }
  NF {
    f = $0; gsub(/\\/, "/", f); lf = norm(f)
    if (index(lf, a) == 1) f = substr(f, length(f) - length(lf) + length(a) + 1)
    else if (index(lf, b) == 1) f = substr(f, length(f) - length(lf) + length(b) + 1)
    else if (f ~ /^\// || f ~ /^[A-Za-z]:\//) next
    sub(/^\.\//, "", f); print f
  }' | sort -u | while IFS= read -r f; do [ -f "$f" ] && printf '%s\n' "$f"; done)
[ -n "$FILES" ] || { echo "code-standard: no files to check."; exit 0; }

pick() {  # pick <ext-list> : lines of stdin whose extension is in the list. One process.
  awk -v exts=" $1 " '{ b = $0; sub(/.*\//, "", b); if (index(b, ".") == 0) next; e = tolower(b); sub(/.*\./, "", e); if (index(exts, " " e " ")) print }'
}

NSTACK=0
CONFS=$(active_confs); IFS=$NL
for c in $CONFS; do IFS=$OIFS
  conf_load "$c"
  mine=$(printf '%s\n' "$FILES" | pick "$C_extensions"); [ -n "$mine" ] || continue
  NSTACK=$((NSTACK + 1))
  fexts=${C_format_extensions:-$C_extensions}; lexts=${C_lint_extensions:-$C_extensions}
  M=$(markers)
  # file -> stack root, computed once per directory
  MAP=""
  DIRS=$(printf '%s\n' "$mine" | awk '{ if (index($0, "/")) { sub("/[^/]*$", ""); print } else print "." }' | sort -u)
  IFS=$NL; for d in $DIRS; do IFS=$OIFS; stack_root "$d" "$M"; MAP="$MAP$d$TAB$ROOT_V$NL"; done; IFS=$OIFS
  PAIRS=$(printf '%s\n' "$mine" | awk -F'\t' -v map="$MAP" '
    BEGIN { n = split(map, L, "\n"); for (i = 1; i <= n; i++) { split(L[i], p, "\t"); if (p[1] != "") R[p[1]] = p[2] } }
    { d = $0; if (index(d, "/")) sub("/[^/]*$", "", d); else d = "."; r = R[d]; f = $0
      if (r != "." && index(f, r "/") == 1) f = substr(f, length(r) + 2)
      print r "\t" f }')
  ROOTS=$(printf '%s\n' "$PAIRS" | cut -f1 | sort -u); IFS=$NL
  for root in $ROOTS; do IFS=$OIFS
    inroot=$(printf '%s\n' "$PAIRS" | awk -F'\t' -v r="$root" '$1 == r { print $2 }')
    n=$(printf '%s\n' "$inroot" | grep -c .)
    missing=""
    for t in $C_tool_probe; do available "$t" "$REPO/$root" || missing="$missing $t"; done
    if [ -n "$missing" ]; then note "$C_name ($root):$missing not installed - $n file(s) not checked here; CI checks them"; continue; fi
    CHECKED=$((CHECKED + n))
    ff=$(printf '%s\n' "$inroot" | pick "$fexts")
    set -f; IFS=$NL; set -- $ff; IFS=$OIFS; set +f
    if [ "$FIX" = yes ]; then
      if [ -n "$C_format_fix" ] && [ $# -gt 0 ]; then
        w=$(first_word "$C_format_fix")
        if available "$w" "$REPO/$root"; then
          (cd "$REPO/$root" && sh -c "$(subst_files "$C_format_fix" "$(quote_files "$@")")") && echo "[code-standard] formatted $# $C_name file(s) in $root"
        else note "$C_name format ($root): '$w' is not installed"; fi
      fi
      continue
    fi
    [ -n "$C_format_check" ] && [ $# -gt 0 ] && run_stack_cmd "$C_name" format "$C_format_check" "$root" "$C_violation_exit" "$@"
    if [ -n "$C_lint_cmd" ]; then
      case "$C_lint_cmd" in
        *"{files}"*) lf=$(printf '%s\n' "$inroot" | pick "$lexts")
                     set -f; IFS=$NL; set -- $lf; IFS=$OIFS; set +f
                     [ $# -gt 0 ] && run_stack_cmd "$C_name" lint "$C_lint_cmd" "$root" "" "$@" ;;
        *)           run_stack_cmd "$C_name" lint "$C_lint_cmd" "$root" "" ;;
      esac
    fi
  done; IFS=$OIFS
done; IFS=$OIFS

[ "$FIX" = yes ] && { [ -n "$NOTES" ] && printf '%s' "$NOTES"; exit 0; }
[ -n "$OUTPUT" ] && printf '%s' "$OUTPUT"
[ -n "$NOTES" ] && printf '%s' "$NOTES"
if [ "$NSTACK" -eq 0 ]; then echo "code-standard: no changed file belongs to an active stack."; exit 0; fi
if [ "$VIOL" -gt 0 ]; then
  echo "code-standard: $VIOL violation(s). Fix them, or apply the formatters: sh .aidlc/hooks/code-standard.sh --fix --files <files>"
  exit 1
fi
echo "code-standard: $CHECKED file(s) checked, clean."
exit 0
