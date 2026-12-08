#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/calendar/date_refresh.qml"
CLOCK="$ROOT/js/calendar/CalendarDateClock.js"
SERVICE="$ROOT/services/CalendarNotes.qml"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -s "$SUITE" && -s "$CLOCK" && -s "$SERVICE" ]] || {
  echo 'Calendar date-refresh QML suite or production sources are missing' >&2
  exit 1
}
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 4 ]] || {
  echo 'Calendar date-refresh QML suite must contain four cases' >&2
  exit 1
}
grep -Fq 'Test.finish("calendar-date-refresh", 4)' "$SUITE" || {
  echo 'Calendar date-refresh QML suite result marker is incorrect' >&2
  exit 1
}
qsw_assert_delimiter_balance "$SUITE" 'Calendar date-refresh QML suite delimiters'
qsw_assert_delimiter_balance "$SERVICE" 'CalendarNotes service delimiters'

registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_calendar_date_refresh_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
  echo 'Calendar date-refresh QML suite must be registered exactly once' >&2
  exit 1
}
bash -n "$RUNNER"

if binary="$($RUNNER --resolve 2>&1)"; then
  printf 'Quickshell runtime available: %s\n' "$binary"
  "$RUNNER" "$SUITE"
else
  status=$?
  [[ "$status" -eq 77 ]] || {
    printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2
    exit 1
  }
  printf 'SKIP: Calendar date-refresh QML suite not executed: %s\n' "$binary"
fi
printf 'Calendar date-refresh QML suite: four cases registered and guarded: OK\n'
