#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
HELPER="$ROOT/js/timer/AlarmTime.js"
WIDGET="$ROOT/components/TimerWidget.qml"
BUTTON="$ROOT/components/TimerAlarmTimeButton.qml"
SUITE="$ROOT/tests/qml/timer/alarm_time_controls.qml"
CHECK="$ROOT/CHECK.sh"

for file in "$HELPER" "$WIDGET" "$BUTTON" "$SUITE"; do
  [[ -s "$file" ]] || { printf 'Alarm time controls: missing %s\n' "$file" >&2; exit 1; }
done

qsw_assert_contains "$WIDGET" 'import "../js/timer/AlarmTime.js" as AlarmTime' 'TimerWidget imports shared alarm time arithmetic'
qsw_assert_contains "$WIDGET" 'AlarmTime.adjustTarget(' 'alarm wheel uses shared, testable time arithmetic'
qsw_assert_contains "$WIDGET" 'function resetAlarmTargetHoursToCurrent()' 'hour control exposes current-hour reset'
qsw_assert_contains "$WIDGET" 'AlarmTime.setHourToCurrent(root.alarmTarget, new Date())' 'middle-click changes only the selected hour'
qsw_assert_contains "$WIDGET" 'acceptedButtons: Qt.LeftButton | Qt.MiddleButton' 'hour control accepts middle-click'
qsw_assert_contains "$WIDGET" 'root.resetAlarmTargetHoursToCurrent()' 'hour middle-click is routed to current-hour reset'
qsw_assert_contains "$WIDGET" '(wheelEvent.modifiers & Qt.ShiftModifier) !== 0' 'Shift-wheel selects ten-unit alarm adjustment'
qsw_assert_contains "$HELPER" 'const step = accelerated ? 10 : 1' 'shared alarm arithmetic implements one/ten-unit steps'
qsw_assert_contains "$HELPER" 'next.setHours(now.getHours())' 'current-hour reset preserves the selected date and minute'
qsw_assert_contains "$SUITE" 'Test.finish("timer-alarm-time-controls", 4)' 'QML suite has its expected result marker'

qsw_assert_delimiter_balance "$HELPER" 'Alarm time helper delimiters'
qsw_assert_delimiter_balance "$WIDGET" 'TimerWidget delimiters'
qsw_assert_delimiter_balance "$SUITE" 'Alarm time QML suite delimiters'

registered="$(grep -Fxc 'run_test "$ROOT/tests/timer/test_timer_alarm_time_controls.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || { echo 'Alarm time controls behavior test must be registered exactly once' >&2; exit 1; }
echo 'Alarm time controls: Shift-wheel and current-hour middle-click contracts: OK'
