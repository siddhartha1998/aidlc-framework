#!/bin/sh
# coverage-check.sh — line-coverage floor in CI, for every stack, from the reports the tests wrote.
#
# Run after the test step. It reads every coverage report under the repository and sums them:
#   Cobertura XML   .NET (coverlet), Python (coverage xml), PHP, Ruby ...  lines-covered/lines-valid
#   LCOV            Node, Angular, React (jest/karma/vitest), Dart, Rust   LH / LF
#   JaCoCo XML      Java, Kotlin, Scala                                    LINE counter
#   Go profile      go test -coverprofile=coverage.out                     statements
# Each stack's coverage_cmd (stacks/<stack>/stack.conf) produces one of these.
#
#   coverage-check.sh                       find the reports, compare with coverage_min
#   coverage-check.sh --report <file> ...   only these reports
#
# coverage_mode in aidlc.yaml: off | warn (print) | enforce (fail below the floor, or with no report:
# a gate that passes when the report is missing passes when someone deletes the coverage flag).

set -u
HOOKDIR=$(cd "$(dirname "$0")" && pwd)
. "$HOOKDIR/aidlc-config.sh"
REPORTS=""
while [ $# -gt 0 ]; do
  case "$1" in --report) REPORTS="$REPORTS $2"; shift 2 ;; *) shift ;; esac
done
TOP=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
unset AIDLC_PRELOADED_FILE; aidlc_load "$TOP"
MODE=$AIDLC_COVERAGE_MODE; MIN=$AIDLC_COVERAGE_MIN
[ "$MODE" = off ] && { echo "coverage-check: off (coverage_mode in aidlc.yaml)"; exit 0; }

fail() { echo "coverage-check: $1"; [ "$MODE" = enforce ] && exit 1; echo "(coverage_mode: warn - not failing the build)"; exit 0; }

if [ -z "$REPORTS" ]; then
  REPORTS=$(find "$TOP" \( -name node_modules -o -name .git -o -name vendor -o -name bin -o -name .venv \) -prune -o -type f \
    \( -name 'coverage.cobertura.xml' -o -name 'cobertura*.xml' -o -name 'coverage.xml' -o -name 'lcov.info' \
       -o -name 'jacoco*.xml' -o -name 'coverage.out' -o -name 'cover.out' \) -print 2>/dev/null)
fi
[ -n "$REPORTS" ] || fail "no coverage report found. Run the tests with coverage (coverage_cmd in the stack, e.g.
  dotnet test --collect:\"XPlat Code Coverage\" | npm test -- --coverage | pytest --cov --cov-report=xml
  | go test -coverprofile=coverage.out ./... | mvn verify with the jacoco plugin)."

COV=0; TOT=0
for r in $REPORTS; do
  [ -f "$r" ] || continue
  case "$r" in
    *lcov.info)
      set -- $(awk -F: '/^LH:/{h+=$2} /^LF:/{f+=$2} END{print h+0, f+0}' "$r") ;;
    *jacoco*.xml)
      # Report-level counters close the file; the last LINE counter is the whole report's.
      set -- $(tr '>' '\n' < "$r" | grep '<counter type="LINE"' | tail -1 \
               | sed -n 's/.*missed="\([0-9]*\)".*covered="\([0-9]*\)".*/\2 \1/p' | awk '{print $1, $1+$2}') ;;
    *.out)
      set -- $(awk 'NR>1 && NF==3 { n=$2; t+=n; if ($3>0) c+=n } END{print c+0, t+0}' "$r") ;;
    *)
      head -c 2000 "$r" | grep -q '<coverage' || continue          # coverage.xml of some other tool
      lc=$(head -c 2000 "$r" | tr ' ' '\n' | sed -n 's/^lines-covered="\([0-9]*\)".*/\1/p' | head -1)
      lv=$(head -c 2000 "$r" | tr ' ' '\n' | sed -n 's/^lines-valid="\([0-9]*\)".*/\1/p' | head -1)
      if [ -n "$lc" ] && [ -n "$lv" ]; then set -- "$lc" "$lv"
      else
        rate=$(head -c 2000 "$r" | tr ' ' '\n' | sed -n 's/^line-rate="\([0-9.]*\)".*/\1/p' | head -1)
        [ -n "$rate" ] || continue
        set -- $(awk -v x="$rate" 'BEGIN{printf "%d 1000\n", x*1000}')
      fi ;;
  esac
  [ $# -eq 2 ] || continue
  echo "  $(printf '%s' "$r" | sed "s|^$TOP/||"): $1 of $2 lines"
  COV=$((COV + $1)); TOT=$((TOT + $2))
done
[ "$TOT" -gt 0 ] || fail "coverage reports found, but none had line counts: $REPORTS"

PCT=$(awk -v c="$COV" -v t="$TOT" 'BEGIN{printf "%.1f", c*100/t}')
if awk -v p="$PCT" -v m="$MIN" 'BEGIN{exit !(p+0 < m+0)}'; then
  fail "line coverage $PCT% is below the floor of $MIN% (coverage_min in aidlc.yaml).
Add tests for the code this change introduces - the uncovered lines are listed in the report."
fi
echo "coverage-check: line coverage $PCT% (floor $MIN%)"
exit 0
