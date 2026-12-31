#!/bin/sh
# security-check.sh — ONE security ruleset, run at every fixed point:
#
#   1. the agent's edits              end of its turn, with 2 (guard_security_edit); after each edit
#                                     only without a git repository (stdin = hook payload)
#   2. at the end of the agent's turn quality-gate.sh        security-check.sh --files <...>
#   3. at commit                      .githooks/pre-commit   security-check.sh --staged
#   4. at pull request                azure-pipelines.yml    security-check.sh --diff origin/<target>
#
# WHY ONE FILE FOR ALL FOUR: a rule that exists at commit but not in CI is skipped with
# --no-verify; a rule that exists in CI but not at edit time is found a day late, after the
# code has been reviewed around it. The same rules at every point means "the standard" is one
# thing, and the earliest point catches it.
#
# Two severities:
#   BLOCK  secrets, injection, disabled TLS validation, insecure deserialisation, XSS sinks.
#          Fails the commit / PR, and at edit time the agent is told to fix it before going on.
#   WARN   needs a human look, not a refusal: AllowAnonymous, IgnoreQueryFilters (tenant
#          isolation), weak hashes, System.Random, empty catch.
#
# A deliberate exception is written ON THE LINE, so it shows up in the diff and in review:
#     var x = ctx.Users.IgnoreQueryFilters(); // aidlc-allow: platform admin lists all tenants
#
# Secret values are never printed -- only file, line and the rule that matched.
#
# No jq, no node. POSIX sh + grep + git.

set -u
HOOKDIR=$(cd "$(dirname "$0")" && pwd)

# SEV@@GLOBS(comma)@@FLAGS@@ERE@@MESSAGE        FLAGS: i = case-insensitive, s = secret (mask)
RULES=$(cat <<'RULES_EOF'
BLOCK@@*@@s@@-----BEGIN ((RSA|EC|DSA|OPENSSH|ENCRYPTED) )?PRIVATE KEY-----@@Private key material in source
BLOCK@@*@@s@@SG\.[A-Za-z0-9_-]{16,}\.[A-Za-z0-9_-]{16,}@@SendGrid API key
BLOCK@@*@@s@@AKIA[0-9A-Z]{16}@@AWS access key id
BLOCK@@*@@s@@AIza[0-9A-Za-z_-]{35}@@Google API key
BLOCK@@*@@s@@gh[pousr]_[A-Za-z0-9]{36}@@GitHub token
BLOCK@@*@@s@@xox[baprs]-[0-9A-Za-z-]{10,}@@Slack token
BLOCK@@*@@s@@sk-(ant-)?[A-Za-z0-9_-]{32,}@@AI provider API key
BLOCK@@*@@s@@AccountKey=[A-Za-z0-9+/=]{40,}@@Azure storage account key
BLOCK@@*@@si@@(SharedAccessSignature|[?&]sig)=[A-Za-z0-9%+/=]{30,}@@Azure SAS signature
BLOCK@@appsettings*.json,*.config,.env*,*.yml,*.yaml@@si@@"?(apikey|api_key|secret|clientsecret|client_secret|password|pwd|accesskey|access_key|privatekey|private_key|token)"?[[:space:]]*[:=][[:space:]]*"[^"<>${}*]{8,}"@@Secret value in configuration - use user-secrets, Key Vault or an environment variable
BLOCK@@appsettings*.json,*.config,*.yml,*.yaml@@si@@(^|[;"])[[:space:]]*(password|pwd)[[:space:]]*=[[:space:]]*[^;"<>${}*[:space:]]{4,}@@Password inside a connection string
WARN@@*.cs,*.ts@@si@@(password|secret|apikey|api_key|clientsecret)[a-z_]*[[:space:]]*=[[:space:]]*"[^"<>${}*]{8,}"@@Hard-coded credential-looking string literal
BLOCK@@*.cs@@@@(FromSqlRaw|ExecuteSqlRaw|ExecuteSqlRawAsync|SqlQueryRaw)(<[^>]*>)?\([[:space:]]*\$"@@SQL built by string interpolation - use FromSqlInterpolated / SqlQuery with parameters
BLOCK@@*.cs@@@@(FromSqlRaw|ExecuteSqlRaw|ExecuteSqlRawAsync|SqlQueryRaw)(<[^>]*>)?\([^)]*"[[:space:]]*\+@@SQL built by concatenation - use parameters
BLOCK@@*.cs@@@@new[[:space:]]+(Sql|Npgsql)Command\([[:space:]]*(\$"|[^)]*"[[:space:]]*\+)@@SqlCommand text built from strings - use parameters
BLOCK@@*.cs@@@@ServerCertificateCustomValidationCallback[[:space:]]*=.*=>[[:space:]]*true@@TLS certificate validation disabled
BLOCK@@*.cs@@@@DangerousAcceptAnyServerCertificateValidator@@TLS certificate validation disabled
BLOCK@@*.cs@@@@BinaryFormatter@@BinaryFormatter is insecure deserialisation
BLOCK@@*.cs@@@@TypeNameHandling\.(All|Auto|Objects|Arrays)@@Json.NET TypeNameHandling enables deserialisation attacks
BLOCK@@*.cs@@@@AllowAnyOrigin\(\).*AllowCredentials|AllowCredentials\(\).*AllowAnyOrigin@@CORS: any origin together with credentials
WARN@@*.cs@@@@IgnoreQueryFilters\(@@Bypasses EF global query filters - tenant isolation. Confirm this is a platform-level path
WARN@@*.cs@@@@\[AllowAnonymous\]@@Endpoint opened to anonymous callers - confirm intended
WARN@@*.cs@@@@(MD5|SHA1)\.(Create|HashData)\(|(MD5|SHA1)CryptoServiceProvider@@Weak hash (MD5/SHA1)
WARN@@*.cs@@@@new[[:space:]]+Random\(@@System.Random is predictable - use RandomNumberGenerator for tokens, OTPs and keys
WARN@@*.cs@@@@catch[[:space:]]*(\([^)]*\))?[[:space:]]*\{[[:space:]]*\}@@Empty catch swallows the exception
WARN@@*.cs,*.json@@i@@TrustServerCertificate[[:space:]]*=[[:space:]]*true@@TrustServerCertificate=true disables SQL Server TLS validation - dev only
BLOCK@@*.java@@@@(createQuery|createNativeQuery|executeQuery|executeUpdate|prepareStatement)\([^)]*"[[:space:]]*\+@@SQL/JPQL built by concatenation - use parameters
BLOCK@@*.java@@@@(TrustAllCerts|X509TrustManager[^{]*\{[^}]*return[[:space:]]+null|setHostnameVerifier\([^)]*->[[:space:]]*true|NoopHostnameVerifier)@@TLS certificate or hostname validation disabled
BLOCK@@*.java@@@@new[[:space:]]+ObjectInputStream\(@@Java native deserialisation of untrusted data
BLOCK@@*.java@@@@enableDefaultTyping\(|activateDefaultTyping\(@@Jackson default typing enables deserialisation attacks
WARN@@*.java@@@@\.csrf\([^)]*disable|csrf\(\)\.disable\(\)@@CSRF protection disabled - fine for a pure token API, confirm
WARN@@*.java@@@@new[[:space:]]+Random\(@@java.util.Random is predictable - use SecureRandom for tokens, OTPs and keys
WARN@@*.java@@@@MessageDigest\.getInstance\("(MD5|SHA-?1)"@@Weak hash (MD5/SHA1)
WARN@@*.java@@@@catch[[:space:]]*\([^)]*\)[[:space:]]*\{[[:space:]]*\}@@Empty catch swallows the exception
BLOCK@@application*.properties,application*.yml,application*.yaml@@si@@(password|secret|api[-_.]?key|token)[[:space:]]*[:=][[:space:]]*[^${[:space:]][^[:space:]]{7,}@@Secret value in Spring configuration - use environment variables or a vault
BLOCK@@*.ts@@@@bypassSecurityTrust(Html|Script|Style|Url|ResourceUrl)\(@@Angular sanitiser bypass (XSS)
BLOCK@@*.ts,*.html@@@@(^|[^a-zA-Z0-9_.])eval\(|new[[:space:]]+Function\(@@eval / Function constructor
WARN@@*.ts@@@@\.innerHTML[[:space:]]*=|\.outerHTML[[:space:]]*=|document\.write\(@@Direct DOM HTML write (XSS risk)
WARN@@*.ts@@i@@(localStorage|sessionStorage)\.setItem\([^)]*(token|jwt|password|secret)@@Credential stored in web storage
RULES_EOF
)

# Rules that ADD to the org rules above (a project cannot remove an org rule - that is a framework
# change), same format:
#   - per language: every `security_rules:` line of the active stack confs (.aidlc/stacks/*.conf,
#     or the framework registry filtered by detection - see code-standard.sh --stack-confs)
#   - per project: <repo>/.aidlc/security-rules.txt
# Loaded for the repository the scanned files live in: the cwd for --files/--staged/--diff, the
# edited file's directory in hook mode.
EXTRA_LOADED=no
load_extra_rules() {  # load_extra_rules <dir-inside-the-repo>
  [ "$EXTRA_LOADED" = yes ] && return 0; EXTRA_LOADED=yes
  _top=$(git -C "$1" rev-parse --show-toplevel 2>/dev/null || true)
  [ -n "$_top" ] || return 0
  if [ -f "$HOOKDIR/code-standard.sh" ]; then
    _confs=$(sh "$HOOKDIR/code-standard.sh" --stack-confs --repo "$_top" 2>/dev/null)
    if [ -n "$_confs" ]; then
      _sr=$(printf '%s\n' "$_confs" | while IFS= read -r c; do [ -f "$c" ] && sed -n 's/^security_rules:[[:space:]]*//p' "$c"; done | tr -d '\r')
      [ -n "$_sr" ] && RULES="$RULES
$_sr"
    fi
  fi
  if [ -f "$_top/.aidlc/security-rules.txt" ]; then
    RULES="$RULES
$(grep -v -E '^[[:space:]]*(#|$)' "$_top/.aidlc/security-rules.txt" | tr -d '\r')"
  fi
}

# ---------------------------------------------------------------- scan
FINDINGS=""; NBLOCK=0; NWARN=0

glob_match() {  # glob_match <path> <comma-globs>
  # set -f: the globs are patterns for case, never file names. Without it "*" expanded to the
  # files in the current folder, and the any-file rules (keys, tokens) missed most files.
  b=${1##*/}; old=$IFS; IFS=,; set -f
  for g in $2; do
    # shellcheck disable=SC2254
    case "$b" in $g) IFS=$old; set +f; return 0 ;; esac
  done
  IFS=$old; set +f; return 1
}

scan_file() {
  f="$1"
  [ -f "$f" ] || return 0
  case "$(printf '%s' "$f" | tr '\\' '/')" in
    */node_modules/*|*/bin/*|*/obj/*|*/dist/*|*/.angular/*|*/.git/*|*/coverage/*|*/TestResults/*) return 0 ;;
    */.claude/hooks/*|*/.aidlc/hooks/*|*/.aidlc/stacks/*|*/engine/*|*/stacks/*/stack.conf|*/.aidlc/security-rules.txt) return 0 ;;   # the rules themselves
    *.png|*.jpg|*.jpeg|*.gif|*.ico|*.pdf|*.zip|*.dll|*.exe|*.woff*|*.ttf|*.lock|*package-lock.json) return 0 ;;
  esac
  grep -I -q . "$f" 2>/dev/null || return 0   # binary or empty
  # Most files match no rule. One grep per case-sensitivity over every rule of this file type says
  # so; only a hit (or a grep error, e.g. a bad project rule) goes on to the rule-by-rule scan
  # that names the rule and the lines.
  set --; _ci=""
  while IFS= read -r rule; do
    [ -n "$rule" ] || continue
    r=${rule#*@@}; globs=${r%%@@*}; r=${r#*@@}; flags=${r%%@@*}; r=${r#*@@}; re=${r%%@@*}
    glob_match "$f" "$globs" || continue
    case "$flags" in
      *i*) _ci="$_ci${_ci:+
}$re" ;;
      *) set -- "$@" -e "$re" ;;
    esac
  done <<EOF
$RULES
EOF
  _hit=no
  if [ $# -gt 0 ]; then grep -q -E "$@" "$f" 2>/dev/null; [ $? -eq 1 ] || _hit=yes; fi
  if [ $_hit = no ] && [ -n "$_ci" ]; then grep -q -i -E -e "$_ci" "$f" 2>/dev/null; [ $? -eq 1 ] || _hit=yes; fi
  [ $_hit = yes ] || return 0
  while IFS= read -r rule; do
    [ -n "$rule" ] || continue
    sev=${rule%%@@*};   r=${rule#*@@}
    globs=${r%%@@*};    r=${r#*@@}
    flags=${r%%@@*};    r=${r#*@@}
    re=${r%%@@*};       msg=${r#*@@}
    glob_match "$f" "$globs" || continue
    gi=""; case "$flags" in *i*) gi="-i" ;; esac
    # shellcheck disable=SC2086
    hits=$(grep -n -E $gi -e "$re" "$f" 2>/dev/null | grep -v 'aidlc-allow' | cut -d: -f1 | head -5 | tr '\n' ',' | sed 's/,$//')
    [ -n "$hits" ] || continue
    FINDINGS="$FINDINGS
  [$sev] $f:$hits - $msg"
    if [ "$sev" = BLOCK ]; then NBLOCK=$((NBLOCK + 1)); else NWARN=$((NWARN + 1)); fi
  done <<EOF
$RULES
EOF
}

report_text() {
  [ -n "$FINDINGS" ] || return 0
  printf 'Security check: %s blocking, %s warning\n%s\n' "$NBLOCK" "$NWARN" "$FINDINGS"
  [ "$NBLOCK" -gt 0 ] && printf '\nFix BLOCK findings. A deliberate exception goes on the line itself:  // aidlc-allow: <reason>\n'
  return 0
}

# ---------------------------------------------------------------- modes
case "${1:-}" in
  --files|--staged|--diff) load_extra_rules "$(pwd)" ;;
esac
case "${1:-}" in
  --files)
    shift; for f in "$@"; do scan_file "$f"; done
    report_text; [ "$NBLOCK" -eq 0 ]; exit $? ;;
  --staged)
    files=$(git diff --cached --name-only --diff-filter=ACM 2>/dev/null)
    for f in $files; do scan_file "$f"; done
    report_text; [ "$NBLOCK" -eq 0 ]; exit $? ;;
  --diff)
    base="${2:?usage: security-check.sh --diff <base-ref>}"
    files=$(git diff --name-only --diff-filter=ACM "$base"...HEAD 2>/dev/null)
    for f in $files; do scan_file "$f"; done
    report_text; [ "$NBLOCK" -eq 0 ]; exit $? ;;
esac

# ---------------------------------------------------------------- hook mode (PostToolUse)
PAYLOAD=$(cat)
FILE=$(printf '%s' "$PAYLOAD" | grep -o '"file_path"[[:space:]]*:[[:space:]]*"[^"]*"' | head -1 \
       | sed 's/^"file_path"[[:space:]]*:[[:space:]]*"//; s/"$//' | sed 's#\\\\#/#g')
[ -n "$FILE" ] || exit 0
_fd=$(dirname "$FILE"); [ -d "$_fd" ] || _fd=$(pwd)
load_extra_rules "$_fd"
scan_file "$FILE"
[ -n "$FINDINGS" ] || exit 0

TEXT=$(report_text)
SECURITY_MODE=enforce
if [ -f "$HOOKDIR/aidlc-config.sh" ]; then
  . "$HOOKDIR/aidlc-config.sh"; aidlc_load "$(dirname "$FILE")"; SECURITY_MODE="$AIDLC_SECURITY_MODE"
fi
esc() { printf '%s' "$1" | tr '\\' '/' | tr -d '"' | awk '{ if (NR>1) printf "\\n"; printf "%s", $0 }'; }
if [ "$NBLOCK" -gt 0 ] && [ "$SECURITY_MODE" = enforce ]; then
  printf '{"decision":"block","reason":"%s"}\n' "$(esc "[security - fixed point 1, after edit] $TEXT

Fix the BLOCK findings in this file now, before any other change. For a secret: remove it, read
it from configuration (user-secrets locally, Key Vault / pipeline variables elsewhere) and tell
the developer the value must be ROTATED - it has been on disk and in this session.")"
else
  printf '{"hookSpecificOutput":{"hookEventName":"PostToolUse","additionalContext":"%s"}}\n' "$(esc "[security - fixed point 1, after edit] $TEXT
These are warnings: keep them only if intended, and say so in your reply so the reviewer sees it.")"
fi
exit 0
