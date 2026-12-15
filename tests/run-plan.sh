#!/bin/sh
# run-plan.sh — planning: extract-text.sh (attachments -> SRC-n sources) and
# trace-check.sh --plan (BRD -> PRD -> backlog).
# usage: run-plan.sh <hookdir>
set -u
# Never touch this PC's real PATH, shell startup files or user variables from a test.
export AIDLC_NO_PATH=1 AIDLC_PATH_WINDOWS=no
H=$(cd "$1" && pwd)
T=$(mktemp -d 2>/dev/null || echo "${TMPDIR:-/tmp}/aidlc-plan-$$"); mkdir -p "$T"
pass=0; fail=0
ok_() { pass=$((pass+1)); }
no_() { fail=$((fail+1)); echo "FAIL [$1] ${2:-}"; }
has_text() { if grep -q -F -- "$2" "$3" 2>/dev/null; then ok_; else no_ "$1" "'$2' not in ${3##*/}"; fi; }
want() { case "$3" in *"$2"*) ok_ ;; *) no_ "$1" "want '$2' got: $(printf '%s' "$3" | tr '\n' '|' | cut -c1-200)" ;; esac; }

# ---------------------------------------------------------------- extract-text.sh
S="$T/src"; mkdir -p "$S"
printf 'Refunds over 10k need finance approval.\n' > "$S/notes.txt"
printf 'WEBVTT\n\n1\n00:00:01.000 --> 00:00:03.000\nAsha: merchants must see refund status\n' > "$S/call.vtt"
printf '<html><body><p>Fee is 1.5%%</p><script>x()</script></body></html>' > "$S/page.html"
printf 'PNG' > "$S/board.png"
PY=""; for p in python3 python; do command -v "$p" >/dev/null 2>&1 && "$p" -c 'import zipfile' 2>/dev/null && { PY=$p; break; }; done
if [ -n "$PY" ]; then
  "$PY" - "$S" <<'EOF'
import sys, zipfile, os
d = sys.argv[1]
W = 'xmlns:w="w"'
doc = f'<w:document {W}><w:body><w:p><w:pPr><w:pStyle w:val="Heading1"/></w:pPr><w:r><w:t>Objectives</w:t></w:r></w:p>' \
      '<w:p><w:r><w:t>Cut refund time to 2 days &amp; reduce calls</w:t></w:r></w:p>' \
      '<w:tbl><w:tr><w:tc><w:p><w:r><w:t>Merchant</w:t></w:r></w:p></w:tc><w:tc><w:p><w:r><w:t>30 days</w:t></w:r></w:p></w:tc></w:tr></w:tbl></w:body></w:document>'
with zipfile.ZipFile(os.path.join(d, 'case.docx'), 'w') as z: z.writestr('word/document.xml', doc)
with zipfile.ZipFile(os.path.join(d, 'fees.xlsx'), 'w') as z:
    z.writestr('xl/sharedStrings.xml', '<sst><si><t>Fee</t></si><si><t>Refund</t></si></sst>')
    z.writestr('xl/workbook.xml', '<workbook><sheets><sheet name="Fees" sheetId="1"/></sheets></workbook>')
    z.writestr('xl/worksheets/sheet1.xml', '<worksheet><sheetData><row r="1"><c r="A1" t="s"><v>0</v></c><c r="B1"/><c r="C1"><v>1.5</v></c></row><row r="2"><c r="A2" t="s"><v>1</v></c></row></sheetData></worksheet>')
with zipfile.ZipFile(os.path.join(d, 'deck.pptx'), 'w') as z:
    z.writestr('ppt/slides/slide10.xml', '<p:sld><a:p><a:r><a:t>Slide ten</a:t></a:r></a:p></p:sld>')
    z.writestr('ppt/slides/slide2.xml', '<p:sld><a:p><a:r><a:t>Slide two</a:t></a:r></a:p></p:sld>')
EOF
fi
O="$T/out"
out=$(sh "$H/extract-text.sh" --out "$O" --brief "Merchants want self-service refunds." "$S/notes.txt" "$S/call.vtt" "$S/page.html" "$S/board.png" $( [ -n "$PY" ] && echo "$S/case.docx $S/fees.xlsx $S/deck.pptx" ) 2>&1)
want "brief is SRC-1"            "SRC-1  BA brief" "$out"
has_text "index lists the brief" "| SRC-1 | BA brief" "$O/index.md"
has_text "brief kept verbatim"   "Merchants want self-service refunds." "$O/SRC-1-ba-brief-$(date +%Y-%m-%d).md"
has_text "text file"             "Refunds over 10k need finance approval." "$(ls "$O"/SRC-2-*.md)"
has_text "transcript timestamps stripped" "Asha: merchants must see refund status" "$(ls "$O"/SRC-3-*.md)"
grep -v '^<!--' "$(ls "$O"/SRC-3-*.md)" | grep -q -- '-->' && no_ "transcript cue lines removed" || ok_
has_text "html tags stripped"    "Fee is 1.5%" "$(ls "$O"/SRC-4-*.md)"
grep -q 'x()' "$(ls "$O"/SRC-4-*.md)" && no_ "html script removed" || ok_
has_text "image flagged"         "not extracted" "$O/index.md"
has_text "provenance hash"       "SHA-256" "$(ls "$O"/SRC-2-*.md)"
if [ -n "$PY" ]; then
  D=$(ls "$O"/SRC-6-*.md); X=$(ls "$O"/SRC-7-*.md); P=$(ls "$O"/SRC-8-*.md)
  has_text "docx heading"        "# Objectives" "$D"
  has_text "docx entity decoded" "2 days & reduce calls" "$D"
  has_text "docx table row"      "| Merchant | 30 days |" "$D"
  has_text "xlsx sheet name"     "## Sheet: Fees" "$X"
  has_text "xlsx shared strings + empty cell" "| Fee |  | 1.5 |" "$X"
  has_text "pptx slide order"    "## Slide 2" "$P"
  [ "$(grep -n 'Slide two' "$P" | cut -d: -f1)" -lt "$(grep -n 'Slide ten' "$P" | cut -d: -f1)" ] && ok_ || no_ "pptx numeric slide order"
fi
again=$(sh "$H/extract-text.sh" --out "$O" "$S/notes.txt" 2>&1)
want "same file not registered twice" "already a source: notes.txt (SRC-2)" "$again"

# ---------------------------------------------------------------- trace-check --plan
R="$T/proj"; mkdir -p "$R/docs/planning" "$R/docs/work/101" "$R/docs/work/102"; git -C "$R" init -q
printf 'work_dir: docs/work\nplanning_dir: docs/planning\ntrace_mode: warn\n' > "$R/aidlc.yaml"
plan() { sh "$H/trace-check.sh" --plan --repo "$R" "$@" 2>&1; }
want "no plan yet" "nothing to check" "$(plan)"
cat > "$R/docs/planning/brd.md" <<'EOF'
| Id | Requirement | Objective | Priority | Source |
|---|---|---|---|---|
| BR-1 | Merchants refund without calling support | BO-1 | Must | SRC-1 |
| BR-2 | Finance approves refunds over 10k | BO-2 | Must | SRC-2 |
| BR-3 | Refund reports for audit | BO-2 | Should | |
| ~~BR-4~~ | retired | BO-1 | Could | SRC-1 |
EOF
out=$(plan)
want "BRD alone: BRs uncovered" "BR-1 is not covered" "$out"
want "BRD alone: unsourced BR"  "no source cited: BR-3" "$out"
cat > "$R/docs/planning/prd.md" <<'EOF'
| Id | Requirement | Traces to | Priority | Source |
|---|---|---|---|---|
| FR-1 | The system shall let a merchant start a refund | BR-1 | Must | SRC-1 |
| FR-2 | The system shall route refunds over 10,000 NPR to finance | BR-2 | Must | SRC-2 |
| FR-3 | The system shall export refunds | BR-3, BR-9 | Should | Asha, 2026-12-01 |
| FR-4 | The system shall email receipts | | Could | SRC-1 |
| NFR-1 | Performance: page in 2 s | — | Must | TBD |
EOF
printf '| **Requirement** | FR-1 |\n' > "$R/docs/work/101/story.md"
printf '| **Requirement** | FR-12 |\n' > "$R/docs/work/102/story.md"
out=$(plan)
want "unknown BR"            "FR-3 traces to BR-9, which is not in the BRD" "$out"
want "FR with no BR"         "FR-4 traces to no BR" "$out"
want "unsourced NFR"         "no source cited: NFR-1" "$out"
want "story names unknown FR" "a story names FR-12" "$out"
want "Must FR without story"  "TODO FR-2 (Must) has no story yet" "$out"
case "$out" in *"BR-4"*) no_ "retired BR ignored" ;; *) ok_ ;; esac
case "$out" in *"BR-1 is not covered"*) no_ "covered BR not reported" ;; *) ok_ ;; esac
want "summary counts" "BRD 3 BR, PRD 4 FR + 1 NFR" "$out"
plan >/dev/null; [ $? -eq 0 ] && ok_ || no_ "warn mode exits 0"
plan --mode enforce >/dev/null; [ $? -eq 1 ] && ok_ || no_ "enforce mode exits 1 on gaps"
# fix everything -> clean
cat > "$R/docs/planning/brd.md" <<'EOF'
| Id | Requirement | Objective | Priority | Source |
|---|---|---|---|---|
| BR-1 | Merchants refund without calling support | BO-1 | Must | SRC-1 |
EOF
cat > "$R/docs/planning/prd.md" <<'EOF'
| Id | Requirement | Traces to | Priority | Source |
|---|---|---|---|---|
| FR-1 | The system shall let a merchant start a refund | BR-1 | Must | SRC-1 |
EOF
rm -f "$R/docs/work/102/story.md"
out=$(plan --mode enforce); rc=$?
[ $rc -eq 0 ] && ok_ || no_ "clean plan passes enforce" "$out"
want "clean summary" "0 gap(s), 0 Must FR without a story" "$out"

rm -rf "$T"
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
