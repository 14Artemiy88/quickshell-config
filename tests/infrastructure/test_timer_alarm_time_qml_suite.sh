#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/timer/alarm_time_controls.qml"
HELPER="$ROOT/js/timer/AlarmTime.js"
WIDGET="$ROOT/components/TimerWidget.qml"
SECTION="$ROOT/components/settings/sections/SettingsTimerScheduleSection.qml"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -s "$SUITE" && -s "$HELPER" && -s "$WIDGET" && -s "$SECTION" ]] || {
  echo 'Timer alarm-time QML suite or production sources are missing' >&2
  exit 1
}
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 9 ]] || {
  echo 'Timer alarm-time QML suite must contain nine cases' >&2
  exit 1
}
grep -Fq 'Test.finish("timer-alarm-time-controls", 9)' "$SUITE" || {
  echo 'Timer alarm-time QML suite result marker is incorrect' >&2
  exit 1
}
qsw_assert_delimiter_balance "$SUITE" 'Timer alarm-time QML suite delimiters'

registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_timer_alarm_time_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
  echo 'Timer alarm-time QML suite must be registered exactly once' >&2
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
  printf 'SKIP: Timer alarm-time QML suite not executed: %s\n' "$binary"
fi
printf 'Timer alarm-time QML suite: nine cases registered and guarded: OK\n'
