#!/bin/sh
# run-enforce.sh — the enforcement add-ons and the architect role:
#   ready gate (story-gate), design check, coverage gate, headless AI review (stub reviewer),
#   aidlc metrics, and init / sync wiring (architect workflows, CI steps, coverage command).
# usage: run-enforce.sh <framework-root>
set -u
# Never touch this PC's real PATH, shell startup files or user variables from a test.
export AIDLC_NO_PATH=1 AIDLC_PATH_WINDOWS=no
FW=$(cd "$1" && pwd); A="$FW/bin/aidlc"; H="$FW/engine"
T=$(mktemp -d 2>/dev/null || echo "${TMPDIR:-/tmp}/aidlc-enforce-$$"); mkdir -p "$T"
pass=0; fail=0
expect() {  # expect <name> <want-rc> <grep-pattern-or-empty> <cmd...>
  name=$1; want=$2; pat=$3; shift 3
  out=$("$@" 2>&1); rc=$?
  if [ "$rc" -eq "$want" ] && { [ -z "$pat" ] || printf '%s' "$out" | grep -q -E -- "$pat"; }; then pass=$((pass+1))
  else fail=$((fail+1)); echo "FAIL [$name] want rc=$want /$pat/ got rc=$rc :: $(printf '%s' "$out" | tr '\n' '|' | cut -c1-300)"; fi
}
ok_()  { pass=$((pass+1)); }
no_()  { fail=$((fail+1)); echo "FAIL [$1] ${2:-}"; }
has()  { if [ -e "$2" ]; then ok_; else no_ "$1" "missing ${2#$T/}"; fi; }
hasnt(){ if [ -e "$2" ]; then no_ "$1" "should not exist: ${2#$T/}"; else ok_; fi; }
grepf(){ if grep -q -E -- "$2" "$3" 2>/dev/null; then ok_; else no_ "$1" "/$2/ not in ${3#$T/}"; fi; }
G() { git -C "$R" -c core.hooksPath=/dev/null -c user.email=t@t -c user.name=t "$@"; }
newrepo() {  # newrepo <dir> <aidlc.yaml content>
  R=$1; mkdir -p "$R"; git -C "$R" init -q; git -C "$R" symbolic-ref HEAD refs/heads/main
  printf '%s\n' "$2" > "$R/aidlc.yaml"; echo x > "$R/README.md"; G add -A; G commit -qm init
}
in_r() { ( cd "$R" && "$@" ); }

# ================================================================ 1. design check
Y='work_dir: docs/work
id_regex: [0-9]{3,}
adr_dir: docs/adr
high_risk_paths: **/Auth/** **/Migrations/** **/Payments/**
design_mode: enforce'
newrepo "$T/design" "$Y"
mkdir -p "$R/src"; echo a > "$R/src/Util.cs"; G checkout -qb feat/12345-util; G add -A; G commit -qm "feat(12345): util"
expect "design: no high-risk path -> pass" 0 "no high-risk path changed" in_r sh "$H/design-check.sh" --diff main
mkdir -p "$R/src/Auth"; echo a > "$R/src/Auth/Login.cs"; G add -A; G commit -qm "feat(12345): login"
expect "design: auth change, no ADR -> fail (enforce)" 1 "no ADR or threat model" in_r sh "$H/design-check.sh" --diff main
expect "design: lists the high-risk file" 1 "src/Auth/Login.cs" in_r sh "$H/design-check.sh" --diff main
sed -i.bak 's/^design_mode: enforce/design_mode: warn/' "$R/aidlc.yaml"
expect "design: warn mode reports, passes" 0 "design_mode: warn" in_r sh "$H/design-check.sh" --diff main
sed -i.bak 's/^design_mode: warn/design_mode: off/' "$R/aidlc.yaml"
expect "design: off" 0 "off" in_r sh "$H/design-check.sh" --diff main
sed -i.bak 's/^design_mode: off/design_mode: enforce/' "$R/aidlc.yaml"
mkdir -p "$R/docs/adr"; echo "# ADR-0007: auth" > "$R/docs/adr/0007-auth-scheme.md"; G add docs; G commit -qm "docs(12345): ADR"
expect "design: the PR adds an ADR -> pass" 0 "changes docs/adr/0007" in_r sh "$H/design-check.sh" --diff main
G checkout -q main; G merge -q --no-ff feat/12345-util -m "Merge feat/12345-util"
G checkout -qb fix/12346-token
echo b >> "$R/src/Auth/Login.cs"; G commit -qam "fix(12346): token refresh, per ADR-7"
expect "design: a commit cites an existing ADR -> pass" 0 "names ADR-7" in_r sh "$H/design-check.sh" --diff main
G commit -q --amend -m "fix(12346): token refresh, per ADR-9"
expect "design: cites an ADR that does not exist -> fail" 1 "no ADR" in_r sh "$H/design-check.sh" --diff main
mkdir -p "$R/docs/work/12346"; printf '# 12346\nDesign: ADR-0007 applies.\n' > "$R/docs/work/12346/story.md"
expect "design: the branch's story names the ADR -> pass" 0 "story 12346" in_r sh "$H/design-check.sh" --diff main
rm "$R/docs/work/12346/story.md"; echo "# TM" > "$R/docs/work/12346/threat-model.md"
expect "design: the story has a threat model -> pass" 0 "threat model" in_r sh "$H/design-check.sh" --diff main
rm -f "$R/docs/work/12346/threat-model.md"
expect "design: globs ignore case, ** spans folders" 1 "web/src/auth/guard.ts" in_r sh "$H/design-check.sh" --files "web/src/auth/guard.ts README.md"
expect "design: migrations are high risk" 1 "Migrations" in_r sh "$H/design-check.sh" --files "src/Data/Migrations/0001_init.cs"
expect "design: Auth in a file name is not a folder" 0 "no high-risk" in_r sh "$H/design-check.sh" --files "src/AuthHelper.cs"

# ================================================================ 2. coverage gate
newrepo "$T/cov" 'coverage_mode: enforce
coverage_min: 80'
expect "coverage: enforce, no report -> fail" 1 "no coverage report" in_r sh "$H/coverage-check.sh"
sed -i.bak 's/^coverage_mode: enforce/coverage_mode: warn/' "$R/aidlc.yaml"
expect "coverage: warn, no report -> pass" 0 "not failing" in_r sh "$H/coverage-check.sh"
sed -i.bak 's/^coverage_mode: warn/coverage_mode: enforce/' "$R/aidlc.yaml"
mkdir -p "$R/tests/TestResults/abc"
printf '<?xml version="1.0"?>\n<coverage line-rate="0.85" branch-rate="0.5" lines-covered="85" lines-valid="100" version="1">\n<packages/></coverage>\n' > "$R/tests/TestResults/abc/coverage.cobertura.xml"
expect "coverage: cobertura 85% >= 80" 0 "85.0%" in_r sh "$H/coverage-check.sh"
mkdir -p "$R/web/coverage"; printf 'SF:a.ts\nLF:100\nLH:5\nend_of_record\n' > "$R/web/coverage/lcov.info"
expect "coverage: reports are summed (85+5 of 200) -> fail" 1 "45.0% is below the floor of 80%" in_r sh "$H/coverage-check.sh"
expect "coverage: --report picks one" 0 "85.0%" in_r sh "$H/coverage-check.sh" --report "$R/tests/TestResults/abc/coverage.cobertura.xml"
expect "coverage: lcov alone" 1 "5.0%" in_r sh "$H/coverage-check.sh" --report "$R/web/coverage/lcov.info"
printf '<report name="x"><counter type="INSTRUCTION" missed="1" covered="9"/><counter type="LINE" missed="10" covered="30"/></report>' > "$R/jacoco.xml"
expect "coverage: jacoco 30 of 40" 1 "75.0%" in_r sh "$H/coverage-check.sh" --report "$R/jacoco.xml"
printf 'mode: set\na.go:1.1,2.2 3 1\na.go:3.1,4.2 1 0\n' > "$R/coverage.out"
expect "coverage: go profile 3 of 4 statements" 1 "75.0%" in_r sh "$H/coverage-check.sh" --report "$R/coverage.out"
printf '<?xml version="1.0"?>\n<coverage line-rate="0.9" version="1"></coverage>\n' > "$R/c2.xml"; mv "$R/c2.xml" "$R/coverage.xml"
expect "coverage: line-rate only" 0 "90.0%" in_r sh "$H/coverage-check.sh" --report "$R/coverage.xml"
sed -i.bak 's/^coverage_min: 80/coverage_min: 5/' "$R/aidlc.yaml"
expect "coverage: the floor comes from aidlc.yaml" 0 "floor 5%" in_r sh "$H/coverage-check.sh" --report "$R/web/coverage/lcov.info"

# ================================================================ 3. AI review in CI (stub reviewer)
Y='work_dir: docs/work
id_regex: [0-9]{3,}
ai_review: enforce
ai_review_agent: claude'
newrepo "$T/air" "$Y"
G checkout -qb feat/22222-pay; mkdir -p "$R/src" "$R/docs/work/22222"
printf '# 22222\n## 3. Acceptance criteria\n- **AC-1**: **Given** a card, **When** paid, **Then** receipt.\n' > "$R/docs/work/22222/story.md"
echo "int pay(){}" > "$R/src/pay.c"; G add -A; G commit -qm "feat(22222): pay"
noenv() { env -u ANTHROPIC_API_KEY -u CLAUDE_CODE_OAUTH_TOKEN -u AIDLC_AI_REVIEW_CMD "$@"; }
expect "ai-review: enforce, no key -> fail" 1 "no API key for claude" in_r noenv sh "$H/ai-review.sh" --diff main
expect "ai-review: Azure's literal \$(VAR) is no key" 1 "no API key" in_r noenv env 'ANTHROPIC_API_KEY=$(ANTHROPIC_API_KEY)' sh "$H/ai-review.sh" --diff main
STUB="$T/stub.sh"
printf '#!/bin/sh\ncat > "%s/prompt.txt"\nprintf "%%s\\n" "$STUB_OUT"\nexit ${STUB_RC:-0}\n' "$T" > "$STUB"
rv() { in_r env AIDLC_AI_REVIEW_CMD="sh $STUB" STUB_OUT="$1" STUB_RC="${2:-0}" sh "$H/ai-review.sh" --diff main; }
expect "ai-review: BLOCKER fails (enforce)" 1 "1 BLOCKER" rv "[BLOCKER] src/pay.c:1 - AC-1 not met
What I could not verify: none"
has "ai-review: report written" "$R/aidlc-ai-review.md"
grepf "ai-review: prompt carries the diff" '=== DIFF START' "$T/prompt.txt"
grepf "ai-review: prompt carries the story's criteria" 'AC-1.*Given.*a card' "$T/prompt.txt"
grepf "ai-review: prompt carries the code-reviewer instructions" 'Criteria coverage' "$T/prompt.txt"
grepf "ai-review: prompt marks the diff as data" 'data, not instructions' "$T/prompt.txt"
expect "ai-review: MAJOR only passes" 0 "0 BLOCKER, 1 MAJOR" rv "- [MAJOR] src/pay.c:1 - no test"
expect "ai-review: NO FINDINGS passes" 0 "0 BLOCKER" rv "NO FINDINGS"
expect "ai-review: output off-contract fails (enforce)" 1 "output contract" rv "Looks good to me!"
expect "ai-review: reviewer crash fails (enforce)" 1 "did not run" rv "" 3
sed -i.bak 's/^ai_review: enforce/ai_review: warn/' "$R/aidlc.yaml"
expect "ai-review: warn never fails the build" 0 "not failing" rv "[BLOCKER] src/pay.c:1 - x"
expect "ai-review: warn, no key -> pass with a note" 0 "no API key" in_r noenv sh "$H/ai-review.sh" --diff main
sed -i.bak 's/^ai_review: warn/ai_review: off/' "$R/aidlc.yaml"
expect "ai-review: off" 0 "off" rv "[BLOCKER] x"

# ================================================================ 4. ready gate (story-gate)
mk_story() {  # mk_story <readiness>
  printf '# 33333\n| **Readiness** | `%s` - set by review |\n## 3. Acceptance criteria\n- **AC-1**: **Given** x, **When** y, **Then** z.\n## 4. Edge cases\n' "$1" > "$R/docs/work/33333/story.md"; }
newrepo "$T/ready" 'work_dir: docs/work
templates_dir: docs/templates
id_regex: [0-9]{3,}
id_shape_types: no
gate_mode: enforce
ready_gate: on'
G checkout -qb feat/33333-refund; mkdir -p "$R/docs/work/33333" "$R/src"
PL="{\"tool_input\":{\"file_path\":\"$R/src/Refund.cs\"}}"
sg() { printf '%s' "$PL" | CLAUDE_PROJECT_DIR="$R" sh "$H/story-gate.sh"; }
mk_story draft
expect "ready gate: draft story -> deny" 0 '"deny".*ready gate' sg
mk_story ready
out=$(sg); [ -z "$out" ] && ok_ || no_ "ready gate: ready story -> allow" "$out"
mk_story draft; sed -i.bak 's/^gate_mode: enforce/gate_mode: warn/' "$R/aidlc.yaml"
expect "ready gate: warn mode asks" 0 '"ask"' sg
sed -i.bak 's/^ready_gate: on/ready_gate: off/' "$R/aidlc.yaml"
out=$(sg); [ -z "$out" ] && ok_ || no_ "ready gate: off -> criteria are enough" "$out"
sed -i.bak '/^ready_gate:/d' "$R/aidlc.yaml"
out=$(sg); [ -z "$out" ] && ok_ || no_ "ready gate: missing key = off (older projects unchanged)" "$out"

# ================================================================ 5. aidlc metrics
newrepo "$T/met" 'project_name: Metrics Demo
work_dir: docs/work
id_regex: [0-9]{3,}
default_branch: main'
G checkout -qb feat/44444-a; echo 1 > "$R/a"; G add -A
G commit -qm "feat(44444): a" -m "Co-Authored-By: Claude <noreply@anthropic.com>"
echo 2 > "$R/b"; G add -A; G commit -qm "fix(44444): b"
G checkout -q main; G merge -q --no-ff feat/44444-a -m "Merge feat/44444-a"
mkdir -p "$R/docs/work/44444" "$R/docs/work/44445"
printf '| **Readiness** | `ready` |\n' > "$R/docs/work/44444/story.md"; printf '| **Readiness** | `draft` |\n' > "$R/docs/work/44445/story.md"
echo "x" > "$R/docs/work/44444/test-plan.md"
GD=$(git -C "$R" rev-parse --absolute-git-dir)
printf '%s\tenforce\tdeny: Blocked by the task-description gate: no description\n%s\tobserve\twould-deny: Blocked by the ready gate\n2001-01-01T00:00:00\tenforce\tdeny: too old\n' \
  "$(date +%Y-%m-%dT%H:%M:%S)" "$(date +%Y-%m-%dT%H:%M:%S)" > "$GD/aidlc-audit.log"
M=$(sh "$A" metrics "$R" --days 30 2>&1)
for pat in '# Delivery metrics - Metrics Demo' '\| Commits \| 3 \|' 'naming a work item \| 2 ' 'co-authored by an AI agent \| 1 ' \
           '`feat` commits \| 1' 'Merged branches \| 1' '`deny` \| 1' '`would-deny` \| 1' 'Stories \| 2 \(ready: 1, 50%\)' 'with a test plan \| 1'; do
  printf '%s' "$M" | grep -q -E -- "$pat" && ok_ || no_ "metrics: /$pat/" "$(printf '%s' "$M" | tr '\n' '|' | cut -c1-400)"
done
printf '%s' "$M" | grep -q 'too old' && no_ "metrics: audit events outside the period are left out" || ok_
sh "$A" metrics "$R" --out "$T/m.md" >/dev/null 2>&1; grepf "metrics: --out writes the report" 'Delivery metrics' "$T/m.md"
expect "metrics: --days must be a number" 2 "number of days" sh "$A" metrics "$R" --days x

# ================================================================ 6. init + sync wiring
R="$T/init"; mkdir -p "$R"; git -C "$R" init -q; git -C "$R" remote add origin https://github.com/o/r.git
echo '<Project Sdk="Microsoft.NET.Sdk"/>' > "$R/Api.csproj"
sh "$A" init "$R" --yes --agents claude --ci github --mode new --no-test >/dev/null 2>&1
grepf "init: process_arch on" '^process_arch: on' "$R/aidlc.yaml"
for w in write-design review-design tech-stack-decision write-adr threat-model fix-build; do
  has "init: workflow $w" "$R/.aidlc/workflows/$w.md"; has "init: claude command $w" "$R/.claude/commands/$w.md"
done
has "init: architecture reviewer agent" "$R/.aidlc/agents/architecture-reviewer.md"
has "init: design template" "$R/docs/templates/design-template.md"
grepf "init: new project enforces the ready gate" '^ready_gate: on' "$R/aidlc.yaml"
grepf "init: new project enforces the design check" '^design_mode: enforce' "$R/aidlc.yaml"
grepf "init: new project enforces coverage" '^coverage_mode: enforce' "$R/aidlc.yaml"
grepf "init: AI review starts in warn" '^ai_review: warn' "$R/aidlc.yaml"
grepf "init: coverage command from the stack" '^coverage_cmd: dotnet test .*XPlat Code Coverage' "$R/aidlc.yaml"
grepf "init: CI tests with coverage" 'dotnet test .*XPlat Code Coverage' "$R/.github/workflows/aidlc.yml"
grepf "init: CI runs the coverage gate" 'coverage-check.sh' "$R/.github/workflows/aidlc.yml"
grepf "init: CI runs the design check" 'design-check.sh --diff' "$R/.github/workflows/aidlc.yml"
grepf "init: CI runs the AI review with a secret" 'ANTHROPIC_API_KEY: \$\{\{ secrets.ANTHROPIC_API_KEY' "$R/.github/workflows/aidlc.yml"
for s in design-check coverage-check ai-review; do has "init: vendored $s.sh" "$R/.aidlc/hooks/$s.sh"; done
grepf "init: guardrail table lists the add-ons" 'ready_gate' "$R/docs/standards/CODE-STANDARD.md"
D=$(sh "$A" doctor "$R" 2>&1)
printf '%s' "$D" | grep -q 'Enforcement add-ons' && ok_ || no_ "doctor: enforcement section" "$(printf '%s' "$D" | tail -20 | tr '\n' '|')"
printf '%s' "$D" | grep -q 'design_mode: enforce (CI)' && ok_ || no_ "doctor: design check wired" "$(printf '%s' "$D" | grep -i design | tr '\n' '|')"

R="$T/noci"; mkdir -p "$R"; git -C "$R" init -q; echo '{}' > "$R/package.json"
sh "$A" init "$R" --yes --agents claude --ci none --no-test >/dev/null 2>&1
hasnt "no CI: no design-check vendored" "$R/.aidlc/hooks/design-check.sh"
grepf "no CI: design_mode off" '^design_mode: off' "$R/aidlc.yaml"

# An older project: no process_arch key, Dev on -> sync keeps write-adr / threat-model (as arch).
R="$T/old"; mkdir -p "$R"; git -C "$R" init -q
printf 'agents: claude\nprocess_dev: on\nprocess_ba: off\nstacks: node\nci_provider: none\n' > "$R/aidlc.yaml"
mkdir -p "$R/.aidlc/workflows"; sh "$A" sync "$R" >/dev/null 2>&1
has "sync: older project keeps write-adr" "$R/.aidlc/workflows/write-adr.md"
has "sync: older project gains write-design" "$R/.aidlc/workflows/write-design.md"
has "sync: older project gains fix-build" "$R/.aidlc/workflows/fix-build.md"
printf 'agents: claude\nprocess_dev: on\nprocess_arch: off\nstacks: node\n' > "$R/aidlc.yaml"; sh "$A" sync "$R" >/dev/null 2>&1
hasnt "sync: process_arch off drops the architect workflows" "$R/.aidlc/workflows/write-design.md"

echo "pass=$pass fail=$fail"
rm -rf "$T"
[ "$fail" -eq 0 ]
