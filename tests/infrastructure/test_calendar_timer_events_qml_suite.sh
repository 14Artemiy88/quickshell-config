#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/calendar/timer_events.qml"
HELPER="$ROOT/js/calendar/CalendarTimerEvents.js"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -s "$SUITE" && -s "$HELPER" ]] || {
  echo 'Calendar timer-event QML suite or production helper is missing' >&2
  exit 1
}
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 5 ]] || {
  echo 'Calendar timer-event QML suite must contain five cases' >&2
  exit 1
}
grep -Fq 'Test.finish("calendar-timer-events", 5)' "$SUITE" || {
  echo 'Calendar timer-event QML suite result marker is incorrect' >&2
  exit 1
}
qsw_assert_delimiter_balance "$SUITE" 'Calendar timer-event QML suite delimiters'
qsw_assert_delimiter_balance "$HELPER" 'Calendar timer-event helper delimiters'
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_calendar_timer_events_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
  echo 'Calendar timer-event QML suite must be registered exactly once' >&2
  exit 1
}
bash -n "$RUNNER"
if binary="$("$RUNNER" --resolve 2>&1)"; then
  printf 'Quickshell runtime available: %s\n' "$binary"
  "$RUNNER" "$SUITE"
else
  status=$?
  [[ "$status" -eq 77 ]] || {
    printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2
    exit 1
  }
  printf 'SKIP: Calendar timer-event QML suite not executed: %s\n' "$binary"
fi
printf 'Calendar timer-event QML suite: five cases registered and guarded: OK\n'
