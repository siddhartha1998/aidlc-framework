#!/bin/sh
# run-trace.sh — proves trace-check.sh: AC -> test-plan TC -> tagged test code.
# usage: run-trace.sh <hookdir>
set -u
# Never touch this PC's real PATH, shell startup files or user variables from a test.
export AIDLC_NO_PATH=1 AIDLC_PATH_WINDOWS=no
H=$(cd "$1" && pwd)
T=$(mktemp -d 2>/dev/null || echo "${TMPDIR:-/tmp}/aidlc-trace-$$"); mkdir -p "$T"
pass=0; fail=0
expect() {  # expect <name> <want-rc> <grep-pattern-or-empty> <cmd...>
  name=$1; want=$2; pat=$3; shift 3
  out=$("$@" 2>&1); rc=$?
  if [ "$rc" -eq "$want" ] && { [ -z "$pat" ] || printf '%s' "$out" | grep -q -E -- "$pat"; }; then pass=$((pass+1))
  else fail=$((fail+1)); echo "FAIL [$name] want rc=$want /$pat/ got rc=$rc :: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"; fi
}
tc() { sh "$H/trace-check.sh" --repo "$R" "$@"; }

R="$T/repo"; mkdir -p "$R/docs/work/PAY-1" "$R/docs/work/PAY-2" "$R/tests" "$R/src"
git -C "$R" init -q; git -C "$R" symbolic-ref HEAD refs/heads/feat/PAY-1-refund
printf 'work_dir: docs/work\nid_regex: [A-Z]+-[0-9]+\nid_shape_types: no\ntrace_mode: enforce\n' > "$R/aidlc.yaml"
cat > "$R/docs/work/PAY-1/story.md" <<'EOF'
# PAY-1 Refund
## 3. Acceptance criteria
- **AC-1**: **Given** a paid order, **When** refunded, **Then** the balance is restored.
- **AC-2**: **Given** a refunded order, **When** refunded again, **Then** it is refused.
- **AC-3**: **Given** <state>, **When** <action>, **Then** <observable outcome>.
## 4. Edge cases
EOF
cat > "$R/docs/work/PAY-2/story.md" <<'EOF'
# PAY-2
## 3. Acceptance criteria
- **AC-1**: **Given** x, **When** y, **Then** z.
## 4. Edge cases
EOF

# 1. no test plan at all -> both real ACs are gaps (the template placeholder AC-3 is ignored)
expect "no plan = gap"        1 "no test-plan.md.*2 accep" tc --story PAY-1
expect "warn mode exits 0"    0 "2 gap"                    tc --story PAY-1 --mode warn
expect "off mode skips"       0 "off"                      tc --story PAY-1 --mode off

# 2. plan covers AC-1 only
cat > "$R/docs/work/PAY-1/test-plan.md" <<'EOF'
| TC | Traces to | Case |
|---|---|---|
| TC-1 | AC-1 | refund restores balance |
| TC-2 | AC-1 | partial refund |
EOF
expect "AC-2 untraced"        1 "no test case traces to: AC-2$|AC-2  " tc --story PAY-1
expect "AC-12 is not AC-1"    1 "AC-2"                                  tc --story PAY-1

# 3. plan covers both (one row naming two ACs)
echo "| TC-3 | AC-2, AC-1 | double refund refused |" >> "$R/docs/work/PAY-1/test-plan.md"
expect "plan complete"        0 "2/2 acceptance criteria traced to the test plan" tc --story PAY-1
expect "branch resolves id"   0 "\[PAY-1\] ok"                          tc --branch

# 4. --tests: code must carry ID:AC-n or ID:TC-n
expect "no tagged tests"      1 "no test code tagged for: AC-1"         tc --story PAY-1 --tests
echo '// PAY-1:AC-1 restores balance' > "$R/tests/RefundTests.cs"
echo '// PAY-1:AC-2 in production code does not count' > "$R/src/Refund.cs"
git -C "$R" add -A 2>/dev/null
expect "src tag ignored"      1 "tagged for: AC-2"                      tc --story PAY-1 --tests
echo 'it("PAY-1:TC-3 refuses double refund", () => {})' > "$R/tests/refund.spec.ts"
git -C "$R" add -A 2>/dev/null
expect "TC tag covers AC-2"   0 "to test plan and test code"            tc --story PAY-1 --tests
echo '// PAY-1:AC-10' > "$R/tests/Other.cs"; git -C "$R" rm -q --cached tests/refund.spec.ts
expect "AC-10 is not AC-1x"   1 "tagged for: AC-2"                      tc --story PAY-1 --tests

# 5. --all, and an item without a plan elsewhere
expect "all reports PAY-2"    1 "\[PAY-2\] GAP"                         tc --all

# 6. no work dir reachable -> nothing to check, never a failure
mkdir -p "$T/empty"; git -C "$T/empty" init -q
expect "no work dir"          0 "nothing to check"                      sh "$H/trace-check.sh" --repo "$T/empty" --all
expect "bad arg"              2 ""                                      tc --bogus

rm -rf "$T"
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
