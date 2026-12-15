#!/bin/sh
# run-config.sh — proves the hooks obey aidlc.yaml. Builds throwaway repos under a temp dir.
# usage: run-config.sh <hookdir>
set -u
# Never touch this PC's real PATH, shell startup files or user variables from a test.
export AIDLC_NO_PATH=1 AIDLC_PATH_WINDOWS=no
H=$(cd "$1" && pwd)
T=$(mktemp -d 2>/dev/null || echo "${TMPDIR:-/tmp}/aidlc-cfg-$$"); mkdir -p "$T"
pass=0; fail=0
check() {  # check <name> <want: allow|ask|deny|block|context> <actual-output>
  got=allow
  case "$3" in
    *'"permissionDecision":"deny"'*) got=deny ;;
    *'"permissionDecision":"ask"'*) got=ask ;;
    *'"decision":"block"'*) got=block ;;
    *'additionalContext'*|*'systemMessage'*) got=context ;;
  esac
  if [ "$got" = "$2" ]; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL [$1] want=$2 got=$got :: $(printf '%s' "$3" | cut -c1-200)"; fi
}
edit() { printf '{"session_id":"c","tool_input":{"file_path":"%s"}}' "$1" | CLAUDE_PROJECT_DIR="$2" sh "$H/story-gate.sh" 2>&1; }
bash_() { printf '{"session_id":"c","tool_input":{"command":"%s"},"cwd":"%s"}' "$1" "$2" | CLAUDE_PROJECT_DIR="$2" sh "$H/bash-guard.sh" 2>&1; }
post() { printf '{"session_id":"c","tool_input":{"file_path":"%s"}}' "$1" | CLAUDE_PROJECT_DIR="$2" sh "$H/security-check.sh" 2>&1; }

newrepo() {  # newrepo <dir> <branch>
  rm -rf "$1"; mkdir -p "$1"; git -C "$1" init -q; git -C "$1" symbolic-ref HEAD "refs/heads/$2"
}
story() {  # story <repo> <workdir> <id> : writes a story with one real acceptance criterion
  mkdir -p "$1/$2/$3"
  printf '# %s\n\n## 3. Acceptance criteria\n\n- **AC-1**: **Given** a user, **When** they log in, **Then** they see the dashboard\n\n## 4. Edge cases\n' "$3" > "$1/$2/$3/story.md"
}

# ---------------------------------------------------------------- 1. single-repo Java project, Jira ids
R="$T/java"; newrepo "$R" "feat/PAY-42-refund"
cat > "$R/aidlc.yaml" <<'EOF'
work_dir: docs/work
templates_dir: docs/templates
source_extensions: java xml
feature_source_pattern:
id_shape_types: no
max_tracked_delete: 3
protected_paths: config/prod/*
EOF
mkdir -p "$R/src/main/java" "$R/config/prod"
check "java: no story -> deny"            deny  "$(edit "$R/src/main/java/Refund.java" "$R")"
check "java: .py not source here"          allow "$(edit "$R/scripts/tool.py" "$R")"
check "java: docs always writable"         allow "$(edit "$R/docs/work/PAY-42/story.md" "$R")"
story "$R" docs/work PAY-42
check "java: story with AC -> allow"       allow "$(edit "$R/src/main/java/Refund.java" "$R")"
check "java: PAY-42 is NOT an epic"        allow "$(edit "$R/pom.xml" "$R")"
check "java: protected_paths via edit"     deny  "$(edit "$R/config/prod/db.xml" "$R")"
check "java: protected_paths via shell"    deny  "$(bash_ "echo x > config/prod/db.xml" "$R")"
check "java: aidlc.yaml is protected"      deny  "$(edit "$R/aidlc.yaml" "$R")"
for i in 1 2 3 4 5; do echo "class C$i {}" > "$R/src/main/java/C$i.java"; done
mkdir -p "$R/src/small"; echo a > "$R/src/small/a.java"; echo b > "$R/src/small/b.java"
git -C "$R" add -A >/dev/null 2>&1
check "java: max_tracked_delete=3 -> deny" deny  "$(bash_ "rm -rf src/main" "$R")"
check "java: 2 tracked files -> ask"       ask   "$(bash_ "rm -rf src/small" "$R")"

# ---------------------------------------------------------------- 2. Azure DevOps numeric ids
R="$T/ado"; newrepo "$R" "feat/12345-login"
printf 'work_dir: docs/work\nid_regex: [0-9]{4,}\nid_shape_types: no\nsource_extensions: cs\n' > "$R/aidlc.yaml"
check "ado: numeric id, no story -> deny"  deny  "$(edit "$R/src/Login.cs" "$R")"
story "$R" docs/work 12345
check "ado: numeric id with story -> allow" allow "$(edit "$R/src/Login.cs" "$R")"

# ---------------------------------------------------------------- 3. gate modes for existing projects
R="$T/observe"; newrepo "$R" "main"
printf 'gate_mode: observe\nsource_extensions: ts\n' > "$R/aidlc.yaml"; mkdir -p "$R/aaid_artifacts/implementation"
check "observe: process gate allows"       allow "$(edit "$R/src/app.ts" "$R")"
if grep -q 'would-deny' "$R/.git/aidlc-audit.log" 2>/dev/null; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL [observe: audit log written]"; fi
check "observe: protected still enforced"  deny  "$(edit "$R/.claude/settings.json" "$R")"
check "observe: destructive still enforced" deny "$(bash_ "rm -rf ." "$R")"

R="$T/warn"; newrepo "$R" "main"
printf 'gate_mode: warn\nsource_extensions: ts\n' > "$R/aidlc.yaml"; mkdir -p "$R/aaid_artifacts/implementation"
check "warn: process gate asks"            ask   "$(edit "$R/src/app.ts" "$R")"

# ---------------------------------------------------------------- 4. security_mode and project rules
R="$T/sec"; newrepo "$R" "main"
printf 'security_mode: warn\n' > "$R/aidlc.yaml"
printf 'class X { void a(Db c, string n) { c.Users.FromSqlRaw($"SELECT {n}"); } }\n' > "$R/X.cs"
check "security_mode warn -> context only" context "$(post "$R/X.cs" "$R")"
printf 'security_mode: enforce\n' > "$R/aidlc.yaml"
check "security_mode enforce -> block"     block "$(post "$R/X.cs" "$R")"
mkdir -p "$R/.aidlc"; printf 'BLOCK@@*.cs@@@@LegacyCrypto\\.@@Use the platform crypto service, not LegacyCrypto\n' > "$R/.aidlc/security-rules.txt"
printf 'class Y { void b() { LegacyCrypto.Encrypt(); } }\n' > "$R/Y.cs"
out=$(cd "$R" && sh "$H/security-check.sh" --files Y.cs 2>&1); rc=$?
if [ $rc -ne 0 ] && printf '%s' "$out" | grep -q 'platform crypto'; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL [project security rule] rc=$rc $out"; fi

# ---------------------------------------------------------------- 5. no aidlc.yaml = DataPlane defaults
R="$T/defaults"; newrepo "$R" "feat/E-03-06-x"; mkdir -p "$R/aaid_artifacts/implementation"
check "defaults: E-03-06 story missing"    deny  "$(edit "$R/src/a.cs" "$R")"
newrepo "$R" "epic/E-03"; mkdir -p "$R/aaid_artifacts/implementation"
check "defaults: epic branch -> no code"   deny  "$(edit "$R/src/a.cs" "$R")"

rm -rf "$T"
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
