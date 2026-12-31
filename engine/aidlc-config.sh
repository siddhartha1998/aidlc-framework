#!/bin/sh
# aidlc-config.sh — the ONE place a hook learns what is specific to this repository.
#
# Sourced by every hook. Reads the nearest aidlc.yaml (walking up from a start directory) and
# sets AIDLC_* variables, falling back to defaults. Everything a project legitimately does
# differently lives in its aidlc.yaml -- never in an edited copy of a hook, because copies drift.
#
# aidlc.yaml is flat `key: value` lines (comments with #). That keeps it readable by POSIX sh
# with no yq, jq, node or python on the machine.
#
# Usage in a hook:   . "$HOOKDIR/aidlc-config.sh"; aidlc_load "<dir to start from>"

# ---------------------------------------------------------------- defaults
aidlc_defaults() {
  AIDLC_CONFIG_FILE=""
  AIDLC_WORK_DIR="aaid_artifacts/implementation"      # <ID>/story.md, bug.md, research.md
  AIDLC_TEMPLATES_DIR="aaid_artifacts/templates"      # story-template.md, bug-template.md, ...
  AIDLC_SOURCE_EXT="cs csproj sql props slnx ts tsx js jsx html scss css json java kt py go"
  AIDLC_FEATURE_SRC="src/app/features/{area}/"        # empty = no feature-document gate
  AIDLC_FEATURE_DOC="docs/features/{area}.md"
  AIDLC_MAX_TRACKED_DELETE="20"
  AIDLC_PROTECTED_EXTRA=""                            # extra globs the agent may not modify
  AIDLC_GATE_MODE="enforce"                           # observe | warn | enforce (process gates only)
  AIDLC_SECURITY_MODE="enforce"                       # warn | enforce (security fixed points 1-2)
  AIDLC_ID_REGEX='[A-Za-z]+-[0-9]+(-[0-9]+)*'          # how a work-item id looks inside a branch name
  AIDLC_ID_SHAPE="yes"                                # yes: E-03 = epic, E-03-06 = story (DataPlane)
  AIDLC_PLANNING_ROOT=""                              # absolute; set when an aidlc.yaml is found
  AIDLC_TRACE_MODE="warn"                             # off | warn | enforce  (AC -> TC -> test code)
  AIDLC_TRACE_TEST_GLOBS="test/* tests/* */test/* */tests/* *Tests/* *Test/* *.spec.ts *.test.ts *.spec.js *.test.js *Tests.cs *Test.java *_test.py test_*.py *_test.go e2e/*"
  AIDLC_BUILD_CMD=""; AIDLC_TEST_CMD=""; AIDLC_E2E_CMD=""
  AIDLC_PLANNING_DIR="docs/planning"; AIDLC_ADR_DIR="docs/adr"; AIDLC_RELEASE_DIR="docs/releases"
  AIDLC_INCIDENT_DIR="docs/incidents"; AIDLC_MEMORY_FILE="docs/memory.md"; AIDLC_CODEMAP_FILE="docs/codemap.md"
  AIDLC_CONTEXT_MODE="compact"                         # prompt guidance: compact (full once, then headlines) | full
  AIDLC_ADO_ORG=""; AIDLC_ADO_PROJECT=""; AIDLC_DEFAULT_BRANCH=""
  AIDLC_PROJECT_NAME=""; AIDLC_STACKS=""; AIDLC_AGENTS=""; AIDLC_CI_PROVIDER=""
  AIDLC_P1_MIN_ACS="3"
  # Enforcement add-ons. A key missing from an older aidlc.yaml leaves the add-on OFF: switching
  # a new gate on is a decision for the project (aidlc.yaml, then aidlc sync), never a side effect.
  AIDLC_READY_GATE="off"                               # on: code only for a story reviewed READY
  # The plan gate is the exception: missing = observe, which only logs (plan-gate.sh).
  AIDLC_PLAN_MODE="observe"                            # off | observe | warn | enforce: an approved plan before code
  AIDLC_HIGH_RISK=""                                   # high_risk_paths globs
  AIDLC_DESIGN_MODE="off"                              # off | warn | enforce (CI: ADR/threat model)
  AIDLC_WORK_ITEM_MODE="off"                           # off | warn | enforce (CI: PR tied to a work item, signed off)
  AIDLC_COVERAGE_MODE="off"; AIDLC_COVERAGE_MIN="80"   # CI: line-coverage floor
  AIDLC_AI_REVIEW="off"; AIDLC_AI_REVIEW_AGENT="claude" # CI: headless AI review of the PR diff
  AIDLC_ROLE_MODE="off"; AIDLC_ARCHITECTS=""            # per-person roles (aidlc join): off | warn | enforce
  # Git conventions (GIT-STANDARD.md). Missing keys keep the rules from before they existed:
  # any branch prefix, and the old commit-id rule. aidlc init writes the team's defaults.
  AIDLC_BRANCH_PREFIXES=""                             # allowed <prefix>/ list; empty = not checked
  AIDLC_BRANCH_REQUIRE_ID="yes"                        # yes: a story, task or bug branch carries its work-item id
  AIDLC_COMMIT_TYPES="feat fix refactor perf test docs build ci chore revert style"
  AIDLC_COMMIT_REQUIRE_ID="feat fix refactor perf test revert"   # types that must name a work item
  AIDLC_COMMIT_MAX="72"; AIDLC_COMMIT_PATTERN=""        # subject limit; an ERE replacing the default form
  # Guardrail switches (docs/ARCHITECTURE.md section 3). Every one defaults ON: a key missing
  # from an older aidlc.yaml must never silently switch a guardrail off.
  for _g in $AIDLC_GUARDS; do eval "AIDLC_G_$_g=on"; done
}
AIDLC_GUARDS="guard_destructive guard_intent guard_story guard_protected guard_prompt_context guard_doc guard_security_edit guard_quality hook_pre_commit hook_commit_msg"

# aidlc_guard_on <guard_key> : on unless aidlc.yaml says off AND the platform has not locked it.
aidlc_guard_on() {
  case " ${AIDLC_LOCKED_GUARDS:-} ${AIDLC_MACHINE_LOCKS:-} " in *" $1 "*) return 0 ;; esac
  eval "_v=\${AIDLC_G_$1:-on}"
  [ "$_v" != off ]
}

# ---------------------------------------------------------------- machine policy (org-wide locks)
# An admin-owned file on each developer machine, deployed by the platform team (aidlc policy).
# It applies to every project and every agent, and a project's aidlc.yaml cannot loosen it:
#   locked_guards: guard_destructive guard_protected guard_security_edit
#   min_gate_mode: enforce            (observe < warn < enforce)
#   min_security_mode: enforce
# Location: $AIDLC_POLICY_FILE, else /etc/imark-aidlc/policy.yaml, else (Windows)
# %ProgramData%\imark-aidlc\policy.yaml. Read with built-ins only: it runs on every hook.
aidlc_machine_policy() {
  AIDLC_MACHINE_LOCKS=""; AIDLC_MIN_GATE=""; AIDLC_MIN_SEC=""; AIDLC_POLICY_FOUND=""
  for _pf in "${AIDLC_POLICY_FILE:-}" /etc/imark-aidlc/policy.yaml "${PROGRAMDATA:-${ProgramData:-}}/imark-aidlc/policy.yaml" /c/ProgramData/imark-aidlc/policy.yaml; do
    case "$_pf" in ""|/imark-aidlc/*) continue ;; *\\*) _pf=$(printf '%s' "$_pf" | tr '\\' '/') ;; esac
    [ -f "$_pf" ] && { AIDLC_POLICY_FOUND=$_pf; break; }
  done
  [ -n "$AIDLC_POLICY_FOUND" ] || return 0
  while IFS= read -r _l || [ -n "$_l" ]; do
    case "$_l" in *[[:cntrl:]]) _l=${_l%?} ;; esac          # CRLF file: drop the CR
    case "$_l" in \#*|"") continue ;; esac
    _k=${_l%%:*}; _v=${_l#*:}; _v=${_v# }; _v=${_v%% #*}
    case "$_k" in
      locked_guards)     AIDLC_MACHINE_LOCKS=$_v ;;
      min_gate_mode)     AIDLC_MIN_GATE=$_v ;;
      min_security_mode) AIDLC_MIN_SEC=$_v ;;
    esac
  done < "$AIDLC_POLICY_FOUND"
}
_aidlc_rank() { case "$1" in observe) echo 0 ;; warn) echo 1 ;; enforce) echo 2 ;; *) echo -1 ;; esac; }
aidlc_apply_policy() {  # raise modes to the machine minimum (built-ins only)
  case "$AIDLC_MIN_GATE" in
    enforce) AIDLC_GATE_MODE=enforce ;;
    warn)    [ "$AIDLC_GATE_MODE" = observe ] && AIDLC_GATE_MODE=warn ;;
  esac
  case "$AIDLC_MIN_GATE:$AIDLC_PLAN_MODE" in   # the plan gate is a process gate too (unless switched off)
    enforce:observe|enforce:warn) AIDLC_PLAN_MODE=enforce ;;
    warn:observe) AIDLC_PLAN_MODE=warn ;;
  esac
  [ "$AIDLC_MIN_SEC" = enforce ] && AIDLC_SECURITY_MODE=enforce
  return 0
}

# ---------------------------------------------------------------- loader
# aidlc.yaml is parsed in ONE awk pass into _AC_<key> shell variables. Hooks run on every tool
# call, and on Windows each extra process costs ~30 ms: reading 40 keys with a sed pipeline each
# took seconds per hook, which is how hooks end up hitting agent timeouts.
#
# LAYERED: every aidlc.yaml from the filesystem root down to the start directory is read, outer
# first, so the nearest file wins key by key. A combined project keeps the shared settings
# (agents, guardrails, ids, planning) in the root aidlc.yaml and only what differs per part
# (stacks, build/test commands, source extensions) in backend/aidlc.yaml, frontend/aidlc.yaml.
_aidlc_parse() {  # _aidlc_parse <file> : prints  _AC_key='value'  lines for eval
  awk -v dir="${1%/*}" '
    { sub(/\r$/, "") }
    /^[ \t]*#/ || !/^[ \t]*[a-z][a-z0-9_]*[ \t]*:/ { next }
    {
      line = $0; sub(/^[ \t]*/, "", line)
      k = line; sub(/[ \t]*:.*$/, "", k)
      v = line; sub(/^[a-z0-9_]+[ \t]*:[ \t]*/, "", v)
      sub(/[ \t]#.*$/, "", v); sub(/[ \t]+$/, "", v)
      if (v ~ /^".*"$/ || v ~ /^\047.*\047$/) v = substr(v, 2, length(v) - 2)
      if (seen[k]++) next                                   # first occurrence wins, as before
      gsub(/\047/, "\047\\\047\047", v)
      printf "_AC_%s=\047%s\047\n", k, v
      if (k == "planning_root") printf "_AC__prbase=\047%s\047\n", dir   # relative to ITS file
      keys = keys " " k
    }
    END { printf "_AC_KEYS=\"$_AC_KEYS%s\"\n", keys }' "$1"
}
_c() { eval "v=\${_AC_$1-}"; }                               # v = the key's value, no subshell
_has() { eval "[ -n \"\${_AC_$1+x}\" ]"; }                    # key present at all (may be empty)

aidlc_load() {  # aidlc_load <start-dir>
  d="${1:-${CLAUDE_PROJECT_DIR:-$(pwd)}}"
  case "$d" in *\\*) d=$(printf '%s' "$d" | tr '\\' '/') ;; esac
  [ -d "$d" ] || d=${d%/*}
  _found=""; _chain=""
  while [ -n "$d" ]; do                                 # built-ins only: [ -f ] costs no process
    if [ -f "$d/aidlc.yaml" ]; then
      [ -n "$_found" ] || _found="$d/aidlc.yaml"         # nearest = this repo's / part's own file
      _chain="$d/aidlc.yaml${_chain:+|$_chain}"          # outer first
    fi
    p=${d%/*}; [ "$p" = "$d" ] && break; d="$p"
  done
  # Started by the dispatcher, which already parsed this same chain and exported the result.
  if [ -n "$_chain" ] && [ "$_chain" = "${AIDLC_PRELOADED_FILE:-}" ]; then AIDLC_CONFIG_FILE=$_found; return 0; fi
  aidlc_defaults
  AIDLC_CONFIG_FILE=$_found; AIDLC_CONFIG_CHAIN=$_chain
  aidlc_machine_policy                                   # org-wide locks, every project
  [ -n "$AIDLC_CONFIG_FILE" ] || { aidlc_apply_policy; return 0; }
  f="$AIDLC_CONFIG_FILE"
  for _k in $_AC_KEYS; do unset "_AC_$_k"; done; _AC_KEYS=""; unset _AC__prbase
  _ifs=$IFS; IFS='|'
  for _cf in $_chain; do IFS=$_ifs; eval "$(_aidlc_parse "$_cf")"; done
  IFS=$_ifs

  _c work_dir;            [ -n "$v" ] && AIDLC_WORK_DIR="$v"
  _c planning_marker;     [ -n "$v" ] && AIDLC_WORK_DIR="$v"   # legacy name
  _c templates_dir;       [ -n "$v" ] && AIDLC_TEMPLATES_DIR="$v"
  _c source_extensions;   [ -n "$v" ] && AIDLC_SOURCE_EXT="$v"
  if _has feature_source_pattern; then _c feature_source_pattern; AIDLC_FEATURE_SRC="$v"; fi   # may be empty on purpose
  _c feature_doc_path;    [ -n "$v" ] && AIDLC_FEATURE_DOC="$v"
  _c max_tracked_delete;  [ -n "$v" ] && AIDLC_MAX_TRACKED_DELETE="$v"
  _c protected_paths;     [ -n "$v" ] && AIDLC_PROTECTED_EXTRA="$v"
  _c gate_mode;           case "$v" in observe|warn|enforce) AIDLC_GATE_MODE="$v" ;; esac
  _c security_mode;       case "$v" in warn|enforce) AIDLC_SECURITY_MODE="$v" ;; esac
  _c id_regex;            [ -n "$v" ] && AIDLC_ID_REGEX="$v"
  _c id_shape_types;      case "$v" in yes|no) AIDLC_ID_SHAPE="$v" ;; esac
  _c trace_mode;          case "$v" in off|warn|enforce) AIDLC_TRACE_MODE="$v" ;; esac
  _c trace_test_globs;    [ -n "$v" ] && AIDLC_TRACE_TEST_GLOBS="$v"
  _c build_cmd;  AIDLC_BUILD_CMD="$v";   _c test_cmd; AIDLC_TEST_CMD="$v"

  _c e2e_cmd;    AIDLC_E2E_CMD="$v"
  _c planning_dir;        [ -n "$v" ] && AIDLC_PLANNING_DIR="$v"
  _c adr_dir;             [ -n "$v" ] && AIDLC_ADR_DIR="$v"
  _c release_dir;         [ -n "$v" ] && AIDLC_RELEASE_DIR="$v"
  _c incident_dir;        [ -n "$v" ] && AIDLC_INCIDENT_DIR="$v"
  _c memory_file;         [ -n "$v" ] && AIDLC_MEMORY_FILE="$v"
  _c codemap_file;        [ -n "$v" ] && AIDLC_CODEMAP_FILE="$v"
  _c context_mode;        case "$v" in compact|full) AIDLC_CONTEXT_MODE="$v" ;; esac
  _c ado_org;  AIDLC_ADO_ORG="$v";  _c ado_project; AIDLC_ADO_PROJECT="$v"
  _c default_branch; AIDLC_DEFAULT_BRANCH="$v"
  _c project_name; AIDLC_PROJECT_NAME="$v";  _c stacks; AIDLC_STACKS="$v"
  _c agents; AIDLC_AGENTS="$v";  _c ci_provider; AIDLC_CI_PROVIDER="$v"

  _c p1_min_acs;          [ -n "$v" ] && AIDLC_P1_MIN_ACS="$v"
  _c ready_gate;          case "$v" in on|off) AIDLC_READY_GATE="$v" ;; esac
  _c plan_gate;           case "$v" in off|observe|warn|enforce) AIDLC_PLAN_MODE="$v" ;; esac
  _c high_risk_paths;     AIDLC_HIGH_RISK="$v"
  _c design_mode;         case "$v" in off|warn|enforce) AIDLC_DESIGN_MODE="$v" ;; esac
  _c work_item_mode;      case "$v" in off|warn|enforce) AIDLC_WORK_ITEM_MODE="$v" ;; esac
  _c coverage_mode;       case "$v" in off|warn|enforce) AIDLC_COVERAGE_MODE="$v" ;; esac
  _c coverage_min;        case "$v" in [0-9]|[0-9][0-9]|100) AIDLC_COVERAGE_MIN="$v" ;; esac
  _c ai_review;           case "$v" in off|warn|enforce) AIDLC_AI_REVIEW="$v" ;; esac
  _c ai_review_agent;     case "$v" in claude|codex|gemini) AIDLC_AI_REVIEW_AGENT="$v" ;; esac
  _c role_mode;           case "$v" in off|warn|enforce) AIDLC_ROLE_MODE="$v" ;; esac
  _c architects;          AIDLC_ARCHITECTS="$v"
  _c branch_prefixes;     _commas; AIDLC_BRANCH_PREFIXES="$v"
  _c branch_require_id;   case "$v" in yes|no) AIDLC_BRANCH_REQUIRE_ID="$v" ;; esac
  _c commit_types;        [ -n "$v" ] && { _commas; AIDLC_COMMIT_TYPES="$v"; }
  if _has commit_require_id; then _c commit_require_id; _commas; AIDLC_COMMIT_REQUIRE_ID="$v"; fi   # may be empty: no type needs one
  _c commit_max_length;   case "$v" in [1-9][0-9]|[1-9][0-9][0-9]) AIDLC_COMMIT_MAX="$v" ;; esac
  _c commit_pattern;      AIDLC_COMMIT_PATTERN="$v"
  for _g in $AIDLC_GUARDS; do
    _c "$_g"; case "$v" in off|false|no) eval "AIDLC_G_$_g=off" ;; esac
  done
  # Where work_dir lives, relative to aidlc.yaml: "." for a single repo that keeps its own
  # stories, ".." for a service cloned inside a planning workspace (DataPlane's layout).
  # Resolved against the file that SET it (a part inheriting the root's "." means the root).
  _c planning_root; [ -n "$v" ] || v="."
  _b=${_AC__prbase:-${f%/*}}
  AIDLC_PLANNING_ROOT=$(cd "$_b/$v" 2>/dev/null && pwd) || AIDLC_PLANNING_ROOT=""
  aidlc_apply_policy
  return 0
}
_AC_KEYS=""

# ---------------------------------------------------------------- built-in stand-ins for small tools
# Each process costs 30-200 ms on Windows, and the gates run on every edit.
aidlc_up() { case "$1" in */*) UP=${1%/*}; [ -n "$UP" ] || UP=/ ;; *) UP=. ;; esac; }   # UP = dirname
aidlc_branch() {  # aidlc_branch <repo root> : BRANCH (read from .git/HEAD; git for a worktree)
  BRANCH=""; _h=""
  if [ -f "$1/.git/HEAD" ]; then IFS= read -r _h < "$1/.git/HEAD"; fi
  case "$_h" in
    "ref: refs/heads/"*) BRANCH=${_h#ref: refs/heads/}; case "$BRANCH" in *[[:cntrl:]]) BRANCH=${BRANCH%?} ;; esac ;;
    *) BRANCH=$(git -C "$1" symbolic-ref --short HEAD 2>/dev/null || git -C "$1" rev-parse --abbrev-ref HEAD 2>/dev/null || echo "") ;;
  esac
}
aidlc_id_in() {  # aidlc_id_in <text> : ID, the first work-item id in it, upper case
  ID=$(printf '%s\n' "$1" | grep -o -E -i "${AIDLC_ID_REGEX:-[A-Za-z]+-[0-9]+(-[0-9]+)*}")
  ID=${ID%%"
"*}
  case "$ID" in *[a-z]*) ID=$(printf '%s' "$ID" | tr 'a-z' 'A-Z') ;; esac
}
_commas() { case "$v" in *,*) v=$(printf '%s' "$v" | tr ',' ' ') ;; esac; }

# Kept for callers outside the hooks (bin/aidlc, older scripts): one key, read directly.
_aidlc_get() {  # _aidlc_get <file> <key>
  sed -n "s/^[[:space:]]*$2[[:space:]]*:[[:space:]]*//p" "$1" | head -1 \
    | sed 's/[[:space:]]#.*$//; s/^["'\'']//; s/["'\'']$//; s/[[:space:]]*$//' | tr -d '\r'
}

# The planning root for a gate: found by walking up to an existing work_dir (DataPlane layout,
# works with no aidlc.yaml at all), else the one aidlc.yaml declares -- which also covers a new
# project whose work_dir has no stories in it yet.
aidlc_resolve_root() {  # aidlc_resolve_root <found-by-walk-or-empty>
  if [ -n "$1" ]; then printf '%s' "$1"; else printf '%s' "$AIDLC_PLANNING_ROOT"; fi
}

# ---------------------------------------------------------------- helpers
# Is <path> a source file by this project's definition?
aidlc_is_source() {
  case "$1" in *.*) ext=${1##*.} ;; *) return 1 ;; esac
  case "$ext" in *[A-Z]*) ext=$(printf '%s' "$ext" | tr 'A-Z' 'a-z') ;; esac
  for e in $AIDLC_SOURCE_EXT; do [ "$ext" = "$e" ] && return 0; done
  return 1
}

# Feature area of a source path, from feature_source_pattern ("src/app/features/{area}/").
# Prints nothing when the path is not inside a feature folder or the gate is disabled.
aidlc_feature_area() {
  [ -n "$AIDLC_FEATURE_SRC" ] || return 0
  pre=${AIDLC_FEATURE_SRC%%\{area\}*}
  printf '%s' "$1" | awk -v pre="$pre" '{ i = index($0, pre); if (i == 0) exit
      rest = substr($0, i + length(pre)); j = index(rest, "/"); if (j > 1) print substr(rest, 1, j - 1) }' \
    | sed 's/\([a-z0-9]\)\([A-Z]\)/\1-\2/g' | tr 'A-Z' 'a-z'
}

# Path of the feature document for <area>, relative to the service root.
aidlc_feature_doc() { printf '%s' "$AIDLC_FEATURE_DOC" | sed "s|{area}|$1|g"; }

# ---------------------------------------------------------------- git conventions
# aidlc_branch_check <name> : 0 = the name follows the branch standard (or none is set), else
# AIDLC_BRANCH_WHY says what is wrong and how to name it. The same rule at every point: the
# agent creating a branch (bash-guard), a commit on it (pre-commit) and the pull request (CI).
#   <prefix>/<ID>-<slug>   prefix from branch_prefixes, the id first (branch_require_id), then a
#                          lower-case slug of words joined by hyphens. Improvements (refactor/,
#                          docs/, test/, chore/ ...) may leave the id out; release/<version>.
AIDLC_IMPROVEMENT_PREFIXES="refactor improve improvement chore perf style build ci test docs"
aidlc_branch_check() {
  AIDLC_BRANCH_WHY=""
  _bn=${1#refs/heads/}
  [ -n "$AIDLC_BRANCH_PREFIXES" ] || return 0
  case "$_bn" in ""|HEAD|main|master|develop|development|trunk|dependabot/*|renovate/*|snyk-*|imgbot/*) return 0 ;; esac
  [ "$_bn" = "${AIDLC_DEFAULT_BRANCH:-}" ] && return 0
  _bex="feature/1234-merchant-onboarding, bugfix/1235-transaction-timeout, docs/api-reference"
  _bp=${_bn%%/*}; _br=${_bn#*/}
  if [ "$_bp" = "$_bn" ] || [ -z "$_br" ]; then
    AIDLC_BRANCH_WHY="'$_bn' has no prefix. Name it <prefix>/<ID>-<slug> (e.g. $_bex). Prefixes: $AIDLC_BRANCH_PREFIXES"
    return 1
  fi
  case " $AIDLC_BRANCH_PREFIXES " in
    *" $_bp "*) ;;
    *) AIDLC_BRANCH_WHY="'$_bp/' is not an allowed branch prefix. Use one of: $AIDLC_BRANCH_PREFIXES (branch_prefixes in aidlc.yaml), e.g. $_bex"; return 1 ;;
  esac
  case "$_bp" in release|releases)
    case "$_br" in *[!a-z0-9._-]*|[!a-z0-9]*) AIDLC_BRANCH_WHY="'$_bn': a release branch is $_bp/<version>, e.g. $_bp/2.1.0"; return 1 ;; esac
    return 0 ;;
  esac
  _bid=$(printf '%s\n' "$_br" | grep -o -i -E "^($AIDLC_ID_REGEX)" | head -1)
  _bs=$_br
  if [ -n "$_bid" ]; then
    _bs=${_br#"$_bid"}
    case "$_bs" in ""|-*) _bs=${_bs#-} ;; *) _bid=""; _bs=$_br ;; esac   # 2024x-... is not an id
  fi
  if [ -z "$_bid" ] && [ "$AIDLC_BRANCH_REQUIRE_ID" = yes ]; then
    case " $AIDLC_IMPROVEMENT_PREFIXES " in
      *" $_bp "*) ;;
      *) AIDLC_BRANCH_WHY="'$_bn' names no work item. Put its id right after the prefix: $_bp/<ID>-<slug>, e.g. $_bp/1234-$(printf '%s' "$_br" | tr 'A-Z_ ' 'a-z--' | sed 's/[^a-z0-9-]//g; s/--*/-/g; s/^-//; s/-$//' | cut -c1-40)"; return 1 ;;
    esac
  fi
  if [ -z "$_bs" ]; then
    AIDLC_BRANCH_WHY="'$_bn' has no description after the id: $_bp/${_bid:-<ID>}-<slug>, e.g. $_bp/${_bid:-1234}-merchant-onboarding"; return 1
  fi
  case "$_bs" in
    *[!a-z0-9-]*|-*|*-|*--*)
      AIDLC_BRANCH_WHY="'$_bn': the description must be lower case, words joined by single hyphens (e.g. $_bp/${_bid:+$_bid-}$(printf '%s' "$_bs" | tr 'A-Z_ ' 'a-z--' | sed 's/[^a-z0-9-]//g; s/--*/-/g; s/^-//; s/-$//'))"; return 1 ;;
  esac
  return 0
}

# Extra protected globs from aidlc.yaml.
aidlc_is_protected_extra() {
  [ -n "$AIDLC_PROTECTED_EXTRA" ] || return 1
  set -f
  for g in $AIDLC_PROTECTED_EXTRA; do
    # shellcheck disable=SC2254
    case "$1" in $g|*/$g) set +f; return 0 ;; esac
  done
  set +f; return 1
}

# ---------------------------------------------------------------- roles (one per person)
# Each person's role is THIS clone's git config aidlc.role (aidlc join sets it; never committed):
#   architect  everything
#   dev        everything except architecture decisions (ADRs, designs, threat models, aidlc.yaml)
#   qa         test code, plus documents (test plans, bugs, sign-offs); no product code
#   ops        CI/CD and deployment files (pipelines, Docker, IaC, Helm/K8s), plus documents
#   ba pm      documents only (requirements, stories, plans, reports); no code
# Architect needs the person's git email in aidlc.yaml architects: (init lists whoever set the
# project up; an architect adds others by PR). No role chosen yet counts as dev - a role anyone
# may pick - and the agent is reminded to run aidlc join. role_mode: off | warn | enforce.
aidlc_role() {  # aidlc_role <dir> : AIDLC_ROLE (effective) and AIDLC_ROLE_NOTE
  AIDLC_ROLE_NOTE=""; _r=""
  _gc="$1/.git/config"
  if [ -f "$_gc" ]; then   # built-ins: no process for the common case
    _sec=""
    while IFS= read -r _l || [ -n "$_l" ]; do
      case "$_l" in *[[:cntrl:]]) _l=${_l%?} ;; esac; _l=${_l#"${_l%%[! 	]*}"}
      case "$_l" in
        \[*) _sec=$_l ;;
        role*=*) [ "$_sec" = "[aidlc]" ] && { _r=${_l#*=}; _r=${_r#"${_r%%[! 	]*}"}; _r=${_r%"${_r##*[! 	]}"}; } ;;
      esac
    done < "$_gc"
  else _r=$(git -C "$1" config --get aidlc.role 2>/dev/null); fi
  case "$_r" in
    architect|Architect|arch) _r=architect ;;
    dev|Dev|developer|Developer) _r=dev ;;
    ba|BA|qa|QA|pm|PM|ops|Ops) _r=$(printf '%s' "$_r" | tr 'A-Z' 'a-z') ;;
    "") _r=dev; AIDLC_ROLE_NOTE="No role is chosen on this PC, so you count as a developer. Choose yours: aidlc join (or aidlc role <architect|dev|ba|qa|pm|ops>)." ;;
    *) AIDLC_ROLE_NOTE="'$_r' is not a role (architect dev ba qa pm ops) - counted as a developer. Fix it: aidlc role <role>."; _r=dev ;;
  esac
  if [ "$_r" = architect ]; then
    _e=$(git -C "$1" config --get user.email 2>/dev/null | tr 'A-Z' 'a-z')
    case " $(printf '%s' "$AIDLC_ARCHITECTS" | tr 'A-Z,' 'a-z ') " in
      *" $_e "*) [ -n "$_e" ] || { _r=dev; AIDLC_ROLE_NOTE="git user.email is not set, so the architect role cannot be checked - counted as a developer."; } ;;
      *) _r=dev; AIDLC_ROLE_NOTE="${_e:-Your git email} is not in aidlc.yaml architects, so the architect role does not apply - counted as a developer. An architect adds you by PR." ;;
    esac
  fi
  AIDLC_ROLE=$_r
}
# aidlc_role_kind <abs-or-rel path> [repo root] : AIDLC_KIND = arch | deploy | code | test | doc
aidlc_role_kind() {
  case "$1" in
    */"$AIDLC_ADR_DIR"/*|"$AIDLC_ADR_DIR"/*|*threat-model*.md|*/design.md|design.md|*/"$AIDLC_PLANNING_DIR"/design-*.md|"$AIDLC_PLANNING_DIR"/design-*.md|*/aidlc.yaml|aidlc.yaml)
      AIDLC_KIND=arch; return ;;
  esac
  _rp=$1; [ -n "${2:-}" ] && _rp=${1#"$2"/}
  # CI/CD and deployment: pipelines, containers, infrastructure as code, Helm/Kubernetes
  case "/$_rp" in
    */.github/workflows/*|*/.github/actions/*|*/.gitlab/*|*/.azuredevops/*|*/.pipelines/*|*/pipelines/*|*/.circleci/*|*/deploy/*|*/deployment/*|*/deployments/*|*/infra/*|*/infrastructure/*|*/k8s/*|*/kubernetes/*|*/helm/*|*/charts/*|*/terraform/*|*/ansible/*)
      AIDLC_KIND=deploy; return ;;
  esac
  case "${1##*/}" in
    Dockerfile*|*.dockerfile|.dockerignore|docker-compose*|compose.yml|compose.yaml|Jenkinsfile*|azure-pipelines*.yml|azure-pipelines*.yaml|.gitlab-ci.yml|bitbucket-pipelines.yml|.travis.yml|appveyor.yml|cloudbuild.yaml|buildspec.yml|Chart.yaml|kustomization.yaml|skaffold.yaml|Procfile|serverless.yml|*.tf|*.tfvars|*.bicep|*.bicepparam)
      AIDLC_KIND=deploy; return ;;
  esac
  AIDLC_KIND=doc
  case "${1##*/}" in
    Makefile|*.sh|*.ps1|*.psm1|*.bat|*.cmd|*.gradle|*.gradle.kts|pom.xml|*.csproj|*.sln|*.slnx|*.props|*.targets) AIDLC_KIND=code ;;
  esac
  [ "$AIDLC_KIND" = code ] || aidlc_is_source "$1" && AIDLC_KIND=code
  [ "$AIDLC_KIND" = code ] || return 0
  # a test file, by trace_test_globs (relative path globs, also matched below any folder)
  set -f
  for _g in $AIDLC_TRACE_TEST_GLOBS; do
    # shellcheck disable=SC2254
    case "$_rp" in $_g|*/$_g) AIDLC_KIND=test; break ;; esac
  done
  set +f
}
# aidlc_role_allows <role> <path> [repo root] : 0 = this role may change it; else AIDLC_ROLE_WHY
aidlc_role_allows() {
  [ "$1" = architect ] && return 0
  aidlc_role_kind "$2" "${3:-}"
  case "$1/$AIDLC_KIND" in
    */doc|dev/code|dev/test|dev/deploy|qa/test|ops/deploy) return 0 ;;
    */arch) AIDLC_ROLE_WHY="${2##*/} is an architecture decision (ADR, design, threat model or aidlc.yaml) - only an architect changes it" ;;
    */deploy) AIDLC_ROLE_WHY="${2##*/} is a CI/CD or deployment file - Ops (or a developer or architect) changes it" ;;
    qa/code) AIDLC_ROLE_WHY="${2##*/} is product code - QA writes test code (and test plans, bugs, sign-offs), a developer writes product code" ;;
    ops/*) AIDLC_ROLE_WHY="${2##*/} is $([ "$AIDLC_KIND" = test ] && echo test || echo product) code - Ops changes CI/CD and deployment files and documents, a developer writes code" ;;
    *) AIDLC_ROLE_WHY="${2##*/} is code - the $1 role writes documents (requirements, stories, plans, reports), not code" ;;
  esac
  return 1
}
# aidlc_role_msg : the refusal text for AIDLC_ROLE_WHY, in AIDLC_ROLE_MSG
aidlc_role_msg() {
  AIDLC_ROLE_MSG="[aidlc role] Your role on this PC is $AIDLC_ROLE: $AIDLC_ROLE_WHY.
Do not work around this. Say what should change and why (in the story, the PR or a message to that
role) and leave the change to them. If you do hold that role, choose it: aidlc role <role>
(architect also needs your git email in aidlc.yaml architects).${AIDLC_ROLE_NOTE:+
$AIDLC_ROLE_NOTE}"
}
# aidlc_role_scope : one line on what this role may change (for the prompt reminder)
aidlc_role_scope() {
  case "$AIDLC_ROLE" in
    architect) AIDLC_ROLE_SCOPE="architect - may change everything, including ADRs, designs, threat models and aidlc.yaml" ;;
    dev) AIDLC_ROLE_SCOPE="developer - may change code, tests and documents; not ADRs, designs, threat models or aidlc.yaml (architect)" ;;
    qa) AIDLC_ROLE_SCOPE="QA - may change test code and documents (test plans, bugs, sign-offs); not product code or architecture decisions" ;;
    ops) AIDLC_ROLE_SCOPE="Ops - may change CI/CD and deployment files (pipelines, Docker, infrastructure as code, Helm/Kubernetes) and documents; not product or test code, not architecture decisions" ;;
    *) AIDLC_ROLE_SCOPE="$AIDLC_ROLE - may change documents only (requirements, stories, plans, reports); no code, no architecture decisions" ;;
  esac
}
# aidlc_role_cmd_allows <role> <workflow role label> : may this person run that workflow?
aidlc_role_cmd_allows() {
  case "$1/$2" in architect/*|*/all|*/|dev/ba|dev/qa|dev/pm|dev/ops|dev/dev) return 0 ;; esac
  [ "$1" = "$2" ]
}

# aidlc_wf_field <file> <key> : a front-matter value of a workflow (built-ins: no process)
aidlc_wf_field() {
  _v=""; _i=0
  while IFS= read -r _l && [ $_i -lt 15 ]; do _i=$((_i+1))
    case "$_l" in "$2":*) _v=${_l#"$2":}; _v=${_v# }; case "$_v" in *[[:cntrl:]]) _v=${_v%?} ;; esac; break ;; esac
  done < "$1"
}
# aidlc_next_steps <project> <agent> <role|""> <after> <workflow...> : AIDLC_NEXT, the instruction
# that makes the agent end its reply with the commands that can come next. Workflows this role
# runs are offered, written the way this agent runs them; the rest are named with their owner,
# so the person knows whom to hand over to. An empty role (roles off) offers everything.
aidlc_next_steps() {
  _np=$1; _nag=$2; _nro=$3; _naf=$4; shift 4; _nown=""; _noth=""
  for _nw in "$@"; do
    _nf="$_np/.aidlc/workflows/$_nw.md"; [ -f "$_nf" ] || continue
    aidlc_wf_field "$_nf" role
    case "$_nag" in gemini) _nc="/aidlc:$_nw" ;; codex) _nc="run the $_nw workflow" ;; *) _nc="/$_nw" ;; esac
    if [ -z "$_nro" ] || aidlc_role_cmd_allows "$_nro" "$_v"; then _nown="$_nown
  $_nc - <why, a few words>"
    else _noth="$_noth${_noth:+, }$_nc ($([ "$_v" = arch ] && echo architect || echo "$_v"))"; fi
  done
  AIDLC_NEXT=""
  [ -n "$_nown$_noth" ] || return 0
  AIDLC_NEXT="[aidlc next] $_naf, end your reply with this list, in place of a single Next: line:
Next steps:${_nown:-
  (nothing for your role - hand over)}${_noth:+
Hand over to: $_noth}
Put first the step that fits what this turn did best and mark it (recommended); give each a reason
of a few words; drop one this turn made pointless. Do not run them yourself - the person chooses.
Leave the list out if nothing moved forward (a question, a dead end, a stop to ask)."
}

# Append to the per-clone audit log (under .git, so never committed). Used by observe mode and
# by every hard block, so a team can see what the gates did before tightening them.
aidlc_audit() {
  g=$(git -C "${CLAUDE_PROJECT_DIR:-.}" rev-parse --git-dir 2>/dev/null) || return 0
  case "$g" in /*|[A-Za-z]:*) ;; *) g="${CLAUDE_PROJECT_DIR:-.}/$g" ;; esac
  printf '%s\t%s\t%s\n' "$(date '+%Y-%m-%dT%H:%M:%S')" "$AIDLC_GATE_MODE" "$1" >> "$g/aidlc-audit.log" 2>/dev/null || true
}

_aidlc_json() { printf '%s' "$1" | tr '\\' '/' | tr -d '"' | awk '{ if (NR>1) printf "\\n"; printf "%s", $0 }'; }

# A PROCESS gate refusing a PreToolUse action, honouring gate_mode (or the mode given: plan_gate).
aidlc_process_deny() {  # aidlc_process_deny <message> [mode]
  case "${2:-$AIDLC_GATE_MODE}" in
    observe) aidlc_audit "would-deny: $(printf '%s' "$1" | head -1)"; exit 0 ;;
    warn)    printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"%s"}}\n' \
               "$(_aidlc_json "[aidlc warn mode - this project is adopting the gates; approve to proceed]
$1")"; exit 0 ;;
    *)       aidlc_audit "deny: $(printf '%s' "$1" | head -1)"
             printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' \
               "$(_aidlc_json "$1")"; exit 0 ;;
  esac
}

# A PROCESS gate refusing to let a turn end (Stop), honouring gate_mode.
aidlc_process_block_stop() {  # aidlc_process_block_stop <message>
  case "$AIDLC_GATE_MODE" in
    observe) aidlc_audit "would-block-stop: $(printf '%s' "$1" | head -1)"; exit 0 ;;
    warn)    printf '{"systemMessage":"%s"}\n' "$(_aidlc_json "[aidlc warn mode] $1")"; exit 0 ;;
    *)       printf '{"decision":"block","reason":"%s"}\n' "$(_aidlc_json "$1")"; exit 0 ;;
  esac
}

# aidlc_export : hand this parse to child scripts (the dispatcher's guardrails), which then skip
# re-reading aidlc.yaml when they resolve to the same file. One process saved per guardrail.
aidlc_export() {
  [ -n "$AIDLC_CONFIG_FILE" ] || return 0
  AIDLC_PRELOADED_FILE=$AIDLC_CONFIG_CHAIN
  export AIDLC_PRELOADED_FILE AIDLC_CONFIG_FILE AIDLC_CONFIG_CHAIN AIDLC_WORK_DIR AIDLC_TEMPLATES_DIR AIDLC_SOURCE_EXT \
    AIDLC_FEATURE_SRC AIDLC_FEATURE_DOC AIDLC_MAX_TRACKED_DELETE AIDLC_PROTECTED_EXTRA AIDLC_GATE_MODE \
    AIDLC_SECURITY_MODE AIDLC_ID_REGEX AIDLC_ID_SHAPE AIDLC_PLANNING_ROOT AIDLC_TRACE_MODE \
    AIDLC_TRACE_TEST_GLOBS AIDLC_BUILD_CMD AIDLC_TEST_CMD AIDLC_E2E_CMD \
    AIDLC_PLANNING_DIR AIDLC_ADR_DIR AIDLC_RELEASE_DIR AIDLC_INCIDENT_DIR AIDLC_MEMORY_FILE AIDLC_CODEMAP_FILE AIDLC_CONTEXT_MODE \
    AIDLC_ADO_ORG AIDLC_ADO_PROJECT AIDLC_DEFAULT_BRANCH AIDLC_PROJECT_NAME AIDLC_STACKS AIDLC_AGENTS \
    AIDLC_CI_PROVIDER AIDLC_P1_MIN_ACS AIDLC_READY_GATE AIDLC_PLAN_MODE AIDLC_HIGH_RISK AIDLC_DESIGN_MODE AIDLC_WORK_ITEM_MODE AIDLC_COVERAGE_MODE AIDLC_COVERAGE_MIN AIDLC_AI_REVIEW AIDLC_AI_REVIEW_AGENT AIDLC_ROLE_MODE AIDLC_ARCHITECTS AIDLC_BRANCH_PREFIXES AIDLC_BRANCH_REQUIRE_ID AIDLC_COMMIT_TYPES AIDLC_COMMIT_REQUIRE_ID AIDLC_COMMIT_MAX AIDLC_COMMIT_PATTERN AIDLC_MACHINE_LOCKS AIDLC_MIN_GATE AIDLC_MIN_SEC AIDLC_POLICY_FOUND
  for _g in $AIDLC_GUARDS; do export "AIDLC_G_$_g"; done
}

# Sourcing must not wipe what a parent dispatcher exported.
[ -n "${AIDLC_PRELOADED_FILE:-}" ] || aidlc_defaults
