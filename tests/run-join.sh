#!/bin/sh
# run-join.sh — a project that is already set up:
#   init again changes nothing unless an answer changes (and then only those aidlc.yaml keys),
#   hand edits survive, and 'aidlc join' sets up a teammate's PC without touching project files.
# usage: run-join.sh <framework-root>
set -u
. "$(dirname "$0")/no-tty.sh"   # 'aidlc join' asks on the terminal when there is one
# Never touch this PC's real PATH, shell startup files or user variables from a test.
export AIDLC_NO_PATH=1 AIDLC_PATH_WINDOWS=no
FW=$(cd "$1" && pwd); A="$FW/bin/aidlc"
T=$(mktemp -d 2>/dev/null || echo "${TMPDIR:-/tmp}/aidlc-join-$$"); mkdir -p "$T"
pass=0; fail=0
expect() {  # expect <name> <want-rc> <grep-pattern-or-empty> <cmd...>
  name=$1; want=$2; pat=$3; shift 3
  out=$("$@" 2>&1 </dev/null); rc=$?
  if [ "$rc" -eq "$want" ] && { [ -z "$pat" ] || printf '%s' "$out" | grep -q -E -- "$pat"; }; then pass=$((pass+1))
  else fail=$((fail+1)); echo "FAIL [$name] want rc=$want /$pat/ got rc=$rc :: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-400)"; fi
}
ok_()  { pass=$((pass+1)); }
no_()  { fail=$((fail+1)); echo "FAIL [$1] ${2:-}"; }
has()  { if [ -e "$2" ]; then ok_; else no_ "$1" "missing ${2#$T/}"; fi; }
grepf(){ if grep -q -E -- "$2" "$3" 2>/dev/null; then ok_; else no_ "$1" "/$2/ not in ${3#$T/}"; fi; }
commit_all() { git -C "$1" add -A >/dev/null 2>&1; git -C "$1" -c core.hooksPath=/dev/null -c user.email=t@t -c user.name=t commit -qm setup >/dev/null 2>&1; }
clean() {  # clean <name> <repo> : nothing changed in the working tree
  st=$(git -C "$2" status --porcelain 2>/dev/null)
  if [ -z "$st" ]; then ok_; else no_ "$1" "changed: $(printf '%s' "$st" | tr '\n' ' ' | cut -c1-300)"; fi
}
yv() { sed -n "s/^$2:[[:space:]]*//p" "$1/aidlc.yaml" | head -1 | tr -d '\r'; }
eqv(){ if [ "$(yv "$2" "$3")" = "$4" ]; then ok_; else no_ "$1" "$3 is '$(yv "$2" "$3")', want '$4'"; fi; }

echo "-- single" >&2
# ================================================================ 1. single repo, set up and committed
R="$T/single"; mkdir -p "$R"; git -C "$R" init -q; git -C "$R" symbolic-ref HEAD refs/heads/main
git -C "$R" remote add origin https://github.com/o/r.git; echo '{"name":"x"}' > "$R/package.json"
sh "$A" init "$R" --yes --agents claude --ci github --mode new --no-test >/dev/null 2>&1
has "single: set up" "$R/aidlc.yaml"
commit_all "$R"; clean "single: committed" "$R"

# ---- init again with no changes: says it is set up, writes nothing
expect "rerun: says already set up" 0 "already set up" sh "$A" init "$R" --yes --no-test
expect "rerun: points teammates to join" 0 "aidlc join" sh "$A" init "$R" --yes --no-test
clean "rerun: nothing changed" "$R"

# ---- hand edits survive a re-run (prefilled, not reset to the recommendation)
sed -i.bak -e 's/^gate_mode: .*/gate_mode: warn/' -e 's/^coverage_min: .*/coverage_min: 65/' \
  -e 's/^guard_intent: .*/guard_intent: off/' -e 's/^id_regex: .*/id_regex: SHOP-[0-9]+/' "$R/aidlc.yaml"
rm -f "$R/aidlc.yaml.bak"; echo "# team note: keep" >> "$R/aidlc.yaml"; commit_all "$R"
sh "$A" init "$R" --yes --no-test >/dev/null 2>&1
clean "rerun after hand edits: nothing changed" "$R"
eqv "hand edit kept: gate_mode" "$R" gate_mode warn
eqv "hand edit kept: coverage_min" "$R" coverage_min 65
eqv "hand edit kept: guard_intent" "$R" guard_intent off
eqv "hand edit kept: custom id_regex" "$R" id_regex 'SHOP-[0-9]+'

# ---- a changed answer is written back, alone; the files it needs are added
expect "rerun +codex: reports the key it wrote" 0 "aidlc.yaml: agents: claude codex" sh "$A" init "$R" --yes --agents claude,codex --no-test
eqv "rerun +codex: agents updated" "$R" agents "claude codex"
has "rerun +codex: codex hooks added" "$R/.codex/hooks.json"
n=$(git -C "$R" diff --numstat -- aidlc.yaml | awk '{print $1}')
[ "$n" = 1 ] && ok_ || no_ "rerun +codex: only one aidlc.yaml line changed" "changed $n lines"
grepf "rerun +codex: comment kept" "^# team note: keep" "$R/aidlc.yaml"
eqv "rerun +codex: other hand edits kept" "$R" gate_mode warn
commit_all "$R"

# ---- dry run writes nothing
expect "dry run: shows the change" 0 "ci_provider: azure \(dry run\)" sh "$A" init "$R" --yes --ci azure --dry-run --no-test
clean "dry run: nothing changed" "$R"

# ---- CI provider changed: the CI file appears, the key follows
sh "$A" init "$R" --yes --ci gitlab --no-test >/dev/null 2>&1
eqv "rerun ci gitlab: ci_provider updated" "$R" ci_provider gitlab
has "rerun ci gitlab: pipeline added" "$R/.gitlab-ci.yml"
commit_all "$R"

echo "-- join" >&2
# ================================================================ 2. aidlc join (a teammate's PC)
git -C "$R" config --unset core.hooksPath 2>/dev/null
expect "join: turns on the git hooks" 0 "git hooks on" sh "$A" join "$R" --no-test
[ "$(git -C "$R" config --get core.hooksPath)" = .githooks ] && ok_ || no_ "join: core.hooksPath set" "$(git -C "$R" config --get core.hooksPath)"
expect "join: second time says already on" 0 "git hooks already on" sh "$A" join "$R" --no-test
expect "join: names each agent's step" 0 "Codex: trust the project" sh "$A" join "$R" --no-test
expect "join: checks sign-in" 0 "Connections for" sh "$A" join "$R" --no-test
clean "join: project files untouched" "$R"
mv "$R/.codex/hooks.json" "$T/hooks.json.save"
expect "join: missing agent config fails" 1 "codex: .codex/hooks.json is missing" sh "$A" join "$R" --no-test
mv "$T/hooks.json.save" "$R/.codex/hooks.json"
mkdir -p "$T/bare"
expect "join: not set up -> says who runs init" 2 "not set up yet" sh "$A" join "$T/bare"
expect "init on a set-up project without a terminal re-runs" 0 "current answers" sh "$A" init "$R" --no-test

echo "-- monorepo" >&2
# ================================================================ 2b. aidlc on PATH, .aidlc/aidlc launcher
echo "-- path + launcher" >&2
R="$T/single"
has   "launcher: .aidlc/aidlc"     "$R/.aidlc/aidlc"
has   "launcher: .aidlc/aidlc.cmd" "$R/.aidlc/aidlc.cmd"
grepf "launcher: framework URL"    '^REPO=\$\{AIDLC_REPO:-(https|ssh)://|^REPO=\$\{AIDLC_REPO:-git@' "$R/.aidlc/aidlc"
if grep '^REPO=' "$R/.aidlc/aidlc" | grep -q '://[^/]*@'; then no_ "launcher: no credentials in the URL"; else ok_; fi
grepf "launcher: .cmd stays CRLF"  '^\.aidlc/\*\.cmd text eol=crlf' "$R/.gitattributes"
expect "launcher: runs the installed framework" 0 "^$(cat "$FW/VERSION" | tr -d '\r')\$" env AIDLC_HOME="$FW" sh "$R/.aidlc/aidlc" version
H="$T/home"; mkdir -p "$H"
expect "path: adds a PATH line"     0 "\.bashrc: PATH line" env HOME="$H" AIDLC_PATH_WINDOWS=no sh "$A" path
expect "path: second run is a no-op" 0 "\.bashrc: already has it" env HOME="$H" AIDLC_PATH_WINDOWS=no sh "$A" path
[ "$(grep -c "$FW/bin" "$H/.bashrc")" = 1 ] && ok_ || no_ "path: exactly one PATH line" "$(cat "$H/.bashrc")"
mkdir -p "$T/fwcopy"; cp -r "$FW/bin" "$FW/engine" "$FW/VERSION" "$T/fwcopy/"
expect "path: refuses a temporary copy" 1 "temporary folder" env HOME="$H" sh "$T/fwcopy/bin/aidlc" path
rm -f "$R/.aidlc/aidlc" "$R/.aidlc/aidlc.cmd"
expect "doctor: missing launcher -> warn" 0 "no \.aidlc/aidlc launcher" sh "$A" doctor "$R"
sh "$A" sync "$R" >/dev/null 2>&1
has "sync: puts the launcher back" "$R/.aidlc/aidlc.cmd"
git -C "$R" diff --quiet -- .aidlc/aidlc .aidlc/aidlc.cmd .gitattributes && ok_ || no_ "sync: launcher identical to the committed one" "$(git -C "$R" diff --stat -- .aidlc/aidlc .aidlc/aidlc.cmd .gitattributes)"

# ================================================================ 3. monorepo
R="$T/mono"; mkdir -p "$R/backend" "$R/frontend"; git -C "$R" init -q; git -C "$R" symbolic-ref HEAD refs/heads/main
echo '<Project Sdk="Microsoft.NET.Sdk"></Project>' > "$R/backend/Api.csproj"; echo '{"name":"web"}' > "$R/frontend/package.json"
sh "$A" init "$R" --yes --structure combined --layout monorepo --parts backend=backend,frontend=frontend --agents claude --ci azure --no-test >/dev/null 2>&1
has "mono: part overlay" "$R/backend/aidlc.yaml"
commit_all "$R"
sh "$A" init "$R" --yes --no-test >/dev/null 2>&1
clean "mono rerun: nothing changed" "$R"
eqv "mono rerun: structure kept" "$R" structure combined
eqv "mono rerun: parts kept" "$R" parts "backend=backend frontend=frontend"
git -C "$R" config --unset core.hooksPath 2>/dev/null
expect "mono join" 0 "git hooks on" sh "$A" join "$R" --no-test

echo "-- workspace" >&2
# ================================================================ 4. workspace (planning repo + a repo per part)
R="$T/ws"; mkdir -p "$R/api" "$R/web"; git -C "$R" init -q; git -C "$R/api" init -q; git -C "$R/web" init -q
echo '<Project Sdk="Microsoft.NET.Sdk"></Project>' > "$R/api/Api.csproj"; echo '{"name":"web"}' > "$R/web/package.json"
sh "$A" init "$R" --yes --structure combined --layout workspace --parts api=backend,web=frontend --agents claude --ci github --no-test >/dev/null 2>&1
has "ws: planning yaml" "$R/aidlc.yaml"; has "ws: part yaml" "$R/api/aidlc.yaml"
for r in "$R" "$R/api" "$R/web"; do commit_all "$r"; done
sh "$A" init "$R" --yes --no-test >/dev/null 2>&1
for r in "$R" "$R/api" "$R/web"; do clean "ws rerun: nothing changed in ${r#$T/}" "$r"; done
eqv "ws rerun: layout kept" "$R" layout workspace
eqv "ws rerun: part ci kept" "$R/api" ci_provider github
for r in "$R" "$R/api" "$R/web"; do git -C "$r" config --unset core.hooksPath; done
expect "ws join: every repo" 0 "web/: git hooks on" sh "$A" join "$R" --no-test
[ "$(git -C "$R/api" config --get core.hooksPath)" = .githooks ] && ok_ || no_ "ws join: part hooks on"
rm -rf "$R/web/.git"
expect "ws join: part not cloned -> says so" 0 "web/ is not cloned yet" sh "$A" join "$R" --no-test

rm -rf "$T"
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
