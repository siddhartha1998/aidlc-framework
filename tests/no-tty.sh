# no-tty.sh — sourced by suites that run commands which ask questions (`aidlc join`, sign-in).
# aidlc asks on /dev/tty, so `< /dev/null` does not stop it: started from a real terminal, the test
# waits for an answer for ever. Run the suite again in a session of its own, with no terminal.
# usage, before the suite creates anything:   . "$(dirname "$0")/no-tty.sh"
if (: < /dev/tty) 2>/dev/null; then
  [ -z "${AIDLC_TEST_NO_TTY:-}" ] || { echo "FAIL [no-tty] could not detach $0 from the terminal"; exit 1; }
  export AIDLC_TEST_NO_TTY=1
  if command -v setsid >/dev/null 2>&1; then setsid sh "$0" "$@" < /dev/null &
  elif command -v perl >/dev/null 2>&1; then perl -MPOSIX -e 'POSIX::setsid(); exec @ARGV' sh "$0" "$@" < /dev/null &   # macOS
  else echo "FAIL [no-tty] $0 needs setsid or perl when run from a terminal"; exit 1; fi
  _nt=$!
  trap 'kill -- "-$_nt" 2>/dev/null; exit 130' INT TERM HUP   # Ctrl+C does not reach the other session
  wait "$_nt"; exit $?
fi
