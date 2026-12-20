#!/bin/sh
# run-stacks.sh — proves the stack registry and the engines that read it: conf validity, stack and
# framework detection, code-standard.sh (skip / violation / fix / roots / deps), the quality gate's
# use of it, stack security rules in security-check.sh, and the commit-msg git standard.
# Self-contained: builds throwaway repos in a temp dir. usage: run-stacks.sh [<framework-root>]
set -u
# Never touch this PC's real PATH, shell startup files or user variables from a test.
export AIDLC_NO_PATH=1 AIDLC_PATH_WINDOWS=no
FW=$(cd "${1:-$(dirname "$0")/..}" && pwd)
H="$FW/engine"
T=$(mktemp -d 2>/dev/null || echo "${TMPDIR:-/tmp}/aidlc-stacks-$$"); mkdir -p "$T"
T=$(cd "$T" && pwd)
pass=0; fail=0
ok()  { pass=$((pass+1)); }
bad() { fail=$((fail+1)); echo "FAIL [$1] $2"; }
expect() {  # expect <name> <want-rc> <grep-ERE-or-empty> <cmd...>
  name=$1; want=$2; pat=$3; shift 3
  out=$("$@" 2>&1); rc=$?
  if [ "$rc" -eq "$want" ] && { [ -z "$pat" ] || printf '%s' "$out" | grep -q -E -- "$pat"; }; then ok
  else bad "$name" "want rc=$want /$pat/ got rc=$rc :: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"; fi
}
newrepo() { rm -rf "$1"; mkdir -p "$1"; git -C "$1" init -q; git -C "$1" config core.autocrlf false; }
add_all() { git -C "$1" add -A >/dev/null 2>&1; }
cs() { (cd "$1" && shift && sh "$H/code-standard.sh" "$@"); }

# ---------------------------------------------------------------- 1. every conf is well formed
for c in "$FW"/stacks/*/stack.conf; do
  n=$(basename "$(dirname "$c")")
  for k in name extensions detect; do grep -q "^$k:" "$c" || bad "conf $n" "missing key $k"; done
  [ "$(sed -n 's/^name:[[:space:]]*//p' "$c" | tr -d '\r')" = "$n" ] || bad "conf $n" "name differs from file name"
  sed -n 's/^security_rules:[[:space:]]*//p' "$c" | while IFS= read -r r; do
    nf=$(printf '%s' "$r" | awk -F'@@' '{ print NF }')
    [ "$nf" -eq 5 ] || echo "BADRULE $r"
    sev=${r%%@@*}; case "$sev" in BLOCK|WARN) ;; *) echo "BADRULE $r" ;; esac
    re=$(printf '%s' "$r" | awk -F'@@' '{ print $4 }')
    printf 'x\n' | grep -E -e "$re" >/dev/null 2>&1; [ $? -le 1 ] || echo "BADREGEX $r"
  done | grep -q . && bad "conf $n" "malformed security_rules line(s)" || ok
  for f in $(sed -n 's/^standard_files:[[:space:]]*//p' "$c" | tr -d '\r'); do
    [ -f "$FW/stacks/$n/$f" ] || [ -f "$FW/stacks/common/$f" ] || bad "conf $n" "standard file $f missing"
  done
  [ -f "$FW/stacks/$n/CODE-STANDARD.section.md" ] && ok || bad "conf $n" "CODE-STANDARD.section.md missing"
done

# ---------------------------------------------------------------- 2. detection
R="$T/dotnet"; newrepo "$R"; mkdir -p "$R/src/Api"
printf '<Project Sdk="Microsoft.NET.Sdk.Web"></Project>\n' > "$R/src/Api/Api.csproj"; echo 'class A {}' > "$R/src/Api/A.cs"; add_all "$R"
expect "detect dotnet+aspnetcore" 0 "^dotnet .*roots: src/Api .*aspnetcore" cs "$R" --list-stacks

R="$T/ng"; newrepo "$R"; printf '{ "dependencies": { "@angular/core": "^21.0.0" } }\n' > "$R/package.json"; add_all "$R"
expect "detect node+angular" 0 "^node .*angular" cs "$R" --list-stacks

R="$T/dj"; newrepo "$R"; echo 'django==5.1' > "$R/requirements.txt"; echo 'import django' > "$R/manage.py"; add_all "$R"
expect "detect python+django" 0 "^python .*django" cs "$R" --list-stacks

R="$T/go"; newrepo "$R"; printf 'module x\nrequire github.com/gin-gonic/gin v1.10.0\n' > "$R/go.mod"; add_all "$R"
expect "detect go+gin" 0 "^go .*gin" cs "$R" --list-stacks

R="$T/poly"; newrepo "$R"; mkdir -p "$R/frontend" "$R/backend"
echo '{}' > "$R/frontend/package.json"; echo '[project]' > "$R/backend/pyproject.toml"; add_all "$R"
out=$(cs "$R" --list-stacks 2>&1)
printf '%s' "$out" | grep -q '^node .*frontend' && printf '%s' "$out" | grep -q '^python .*backend' && ok || bad "detect polyglot" "$out"
expect "polyglot confs" 0 "node/stack.conf" cs "$R" --stack-confs

R="$T/sh"; newrepo "$R"; echo 'echo hi' > "$R/run.sh"; add_all "$R"
expect "fallback generic" 0 "generic/stack.conf" cs "$R" --stack-confs

R="$T/vend"; newrepo "$R"; mkdir -p "$R/.aidlc/stacks"; cp "$FW/stacks/go/stack.conf" "$R/.aidlc/stacks/go.conf"; echo '{}' > "$R/package.json"; add_all "$R"
out=$(cs "$R" --stack-confs); case "$out" in *go.conf*node.conf*|*node.conf*) bad "vendored wins" "$out" ;; *go.conf*) ok ;; *) bad "vendored wins" "$out" ;; esac

# ---------------------------------------------------------------- 3. code-standard.sh behaviour
BIN="$T/bin"; mkdir -p "$BIN"
cat > "$BIN/ruff" <<'EOF'
#!/bin/sh
# fake ruff: "format --check f..." / "check f..." fail when a file contains BAD; "format f..." fixes
mode=$1; shift; [ "${1:-}" = "--check" ] && { chk=1; shift; } || chk=0
[ "$mode" = check ] && chk=1
[ "${1:-}" = "--fix" ] && { shift; chk=0; }
rc=0
for f in "$@"; do
  if grep -q BAD "$f"; then
    if [ "$chk" = 1 ]; then echo "would reformat $f (pwd=$(pwd))"; rc=1; else sed 's/BAD/GOOD/' "$f" > "$f.t" && mv "$f.t" "$f"; fi
  fi
done
exit $rc
EOF
cat > "$BIN/aidlc-fake-tool" <<'EOF'
#!/bin/sh
exit 3
EOF
chmod +x "$BIN/ruff" "$BIN/aidlc-fake-tool"

R="$T/py"; newrepo "$R"; mkdir -p "$R/.aidlc/stacks" "$R/svc"
cp "$FW/stacks/python/stack.conf" "$R/.aidlc/stacks/python.conf"
echo '[project]' > "$R/svc/pyproject.toml"; echo 'x = 1' > "$R/svc/ok.py"; echo 'x = BAD' > "$R/svc/bad.py"; add_all "$R"

# tool missing -> skipped with a note, never a failure (PATH without the fake bin; ruff is not
# assumed absent on the machine, so use a conf whose tools cannot exist)
R2="$T/missing"; newrepo "$R2"; mkdir -p "$R2/.aidlc/stacks"
printf 'name: fake\ndetect: *.fk\nextensions: fk\nformat_check: aidlc-no-such-formatter --check {files}\nlint_cmd: aidlc-no-such-linter {files}\n' > "$R2/.aidlc/stacks/fake.conf"
echo 'BAD' > "$R2/a.fk"; add_all "$R2"
expect "missing tool skips"   0 "\[skip\].*aidlc-no-such-formatter.*not installed" cs "$R2" --files a.fk

expect "violation reported"   1 "FAIL python format \(svc\)" env PATH="$BIN:$PATH" sh -c "cd '$R' && sh '$H/code-standard.sh' --files svc/bad.py svc/ok.py"
expect "runs in stack root"   1 "pwd=.*/svc"                 env PATH="$BIN:$PATH" sh -c "cd '$R' && sh '$H/code-standard.sh' --files svc/bad.py"
expect "fix command shown"    1 "Fix: cd svc && ruff format 'bad.py'" env PATH="$BIN:$PATH" sh -c "cd '$R' && sh '$H/code-standard.sh' --files svc/bad.py"
expect "clean file passes"    0 "1 file\(s\) checked, clean" env PATH="$BIN:$PATH" sh -c "cd '$R' && sh '$H/code-standard.sh' --files svc/ok.py"
expect "absolute path works"  1 "FAIL python"                env PATH="$BIN:$PATH" sh -c "cd '$R' && sh '$H/code-standard.sh' --files '$R/svc/bad.py'"
expect "other ext ignored"    0 "no changed file belongs"    env PATH="$BIN:$PATH" sh -c "cd '$R' && echo x > svc/n.txt && sh '$H/code-standard.sh' --files svc/n.txt"
git -C "$R" add svc/bad.py >/dev/null 2>&1
expect "staged mode"          1 "FAIL python format"         env PATH="$BIN:$PATH" sh -c "cd '$R' && sh '$H/code-standard.sh' --staged"
env PATH="$BIN:$PATH" sh -c "cd '$R' && sh '$H/code-standard.sh' --fix --files svc/bad.py" >/dev/null 2>&1
grep -q GOOD "$R/svc/bad.py" && ok || bad "fix mode" "file not rewritten"

# violation_exit: a non-violation exit code is a note, not a failure
printf 'name: fake\ndetect: *.fk\nextensions: fk\nformat_check: aidlc-fake-tool {files}\nviolation_exit: 2\n' > "$R2/.aidlc/stacks/fake.conf"
expect "violation_exit note"  0 "could not run \(exit 3\)"   env PATH="$BIN:$PATH" sh -c "cd '$R2' && sh '$H/code-standard.sh' --files a.fk"
# deps
printf 'name: fake\ndetect: *.fk\nextensions: fk\ndep_scan: echo critical CVE; exit 1\n' > "$R2/.aidlc/stacks/fake.conf"
expect "deps failure"         1 "1 failed"                   cs "$R2" --deps
printf 'name: fake\ndetect: *.fk\nextensions: fk\ndep_scan: exit 0\n' > "$R2/.aidlc/stacks/fake.conf"
expect "deps clean"           0 "0 failed"                   cs "$R2" --deps
expect "usage error"          2 ""                           cs "$R2" --bogus

# ---------------------------------------------------------------- 4. quality gate uses it
mkdir -p "$R/.git/aaid-edits"; printf '%s\n' "$R/svc/ok.py" > "$R/.git/aaid-edits/S1.txt"
echo 'x = BAD' > "$R/svc/ok.py"
out=$(printf '{"session_id":"S1"}' | env PATH="$BIN:$PATH" CLAUDE_PROJECT_DIR="$R" sh "$H/quality-gate.sh" 2>&1)
case "$out" in *'"decision":"block"'*'Code standard'*) ok ;; *) bad "quality gate blocks" "$(printf '%s' "$out" | cut -c1-300)" ;; esac
echo 'x = 1' > "$R/svc/ok.py"
out=$(printf '{"session_id":"S1"}' | env PATH="$BIN:$PATH" CLAUDE_PROJECT_DIR="$R" sh "$H/quality-gate.sh" 2>&1)
[ -z "$out" ] && ok || bad "quality gate passes clean" "$(printf '%s' "$out" | cut -c1-300)"

# ---------------------------------------------------------------- 5. stack security rules
echo 'requests.get(url, verify=False)' > "$R/svc/net.py"
expect "stack rule (vendored)" 1 "TLS certificate validation disabled" sh -c "cd '$R' && sh '$H/security-check.sh' --files svc/net.py"
R3="$T/pyfallback"; newrepo "$R3"; echo '[project]' > "$R3/pyproject.toml"; echo 'requests.get(u, verify=False)' > "$R3/n.py"; add_all "$R3"
expect "stack rule (detected)" 1 "TLS certificate validation disabled" sh -c "cd '$R3' && sh '$H/security-check.sh' --files n.py"
echo 'requests.get(u, verify=False)  # aidlc-allow: test double' > "$R3/n.py"
expect "aidlc-allow honoured"  0 ""                                    sh -c "cd '$R3' && sh '$H/security-check.sh' --files n.py"
out=$(printf '{"tool_input":{"file_path":"%s"}}' "$R/svc/net.py" | sh "$H/security-check.sh" 2>&1)
case "$out" in *'"decision":"block"'*TLS*) ok ;; *) bad "stack rule (hook mode)" "$(printf '%s' "$out" | cut -c1-200)" ;; esac
# Any-file rules ("*") match a file in a sub-folder whatever folder the check runs from. (They
# used to expand "*" to the current folder's file names and miss nearly every file.)
mkdir -p "$R/deep/er"; echo 'key = "AKIAIOSFODNN7EXAMPLE"' > "$R/deep/er/cloud.py"
expect "any-file rule, commit mode (sub-folder)" 1 "AWS access key id" sh -c "cd '$R' && sh '$H/security-check.sh' --files deep/er/cloud.py"
out=$(cd "$T" && printf '{"tool_input":{"file_path":"%s"}}' "$R/deep/er/cloud.py" | sh "$H/security-check.sh" 2>&1)
case "$out" in *'"decision":"block"'*'AWS access key'*) ok ;; *) bad "any-file rule, hook mode from another folder" "$(printf '%s' "$out" | cut -c1-200)" ;; esac
rm -rf "$R/deep"

# ---------------------------------------------------------------- 6. commit-msg (git standard)
R4="$T/cm"; newrepo "$R4"; mkdir -p "$R4/.aidlc/hooks"
cp "$H/aidlc-config.sh" "$R4/.aidlc/hooks/"
printf 'id_regex: [A-Z]+-[0-9]+\n' > "$R4/aidlc.yaml"
msg() { printf '%b' "$2" > "$R4/MSG"; expect "commit-msg: $3" "$1" "${4:-}" sh -c "cd '$R4' && sh '$FW/standards/git/commit-msg' MSG"; }
msg 0 'feat(api): PAY-12 add refund\n'                    "feature with id"
msg 0 'chore: bump deps\n'                                "chore without id"
msg 0 'fix: stop the login loop\n\nRefs: BUG-7\n'         "id in trailer"
msg 0 "Merge branch 'main' into feat/PAY-12-x\n"          "merge commit"
msg 0 'fixup! feat(api): PAY-12 add refund\n'             "fixup"
msg 0 '# comment line\nfeat!: PAY-3 drop v1 API\n'        "breaking marker + comment"
msg 1 'added stuff\n'                                     "free text rejected"      "Conventional Commits"
msg 1 'feat: no id\n'                                     "feature without id"      "must name its work item"
msg 1 'feature: PAY-1 wrong type\n'                       "unknown type"            "Conventional Commits"
msg 1 "feat(api): PAY-12 $(printf '%0.sx' $(seq 1 70))\n" "subject too long"        "limit is 72"

rm -rf "$T"
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
