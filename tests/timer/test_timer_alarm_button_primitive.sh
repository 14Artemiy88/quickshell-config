#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SURFACE="$ROOT/components/primitives/HoverButtonSurface.qml"
ALARM_BUTTON="$ROOT/components/TimerAlarmTimeButton.qml"
TIMER="$ROOT/components/TimerWidget.qml"

for file in "$SURFACE" "$ALARM_BUTTON" "$TIMER"; do test -f "$file"; done

grep -Fq 'Primitives.HoverButtonSurface {' "$ALARM_BUTTON"
grep -Fq 'acceptedButtons: root.acceptedButtons' "$ALARM_BUTTON"
grep -Fq 'wheelEnabled: root.wheelEnabled' "$ALARM_BUTTON"
grep -Fq 'onButtonClicked: button => root.buttonClicked(button)' "$ALARM_BUTTON"
grep -Fq 'onWheelRequested: wheelEvent => root.wheelRequested(wheelEvent)' "$ALARM_BUTTON"
grep -Fq 'font.family: Config.settingsFont' "$ALARM_BUTTON"
grep -Fq 'font.pixelSize: Config.uiFontSize(11)' "$ALARM_BUTTON"

grep -Fq 'function scheduleAlarmTarget()' "$TIMER"
grep -Fq 'function adjustAlarmTarget(unit, wheelEvent)' "$TIMER"
grep -Fq 'function resetAlarmTargetMinutes()' "$TIMER"
grep -Fq 'root.scheduleAlarmTarget()' "$TIMER"
grep -Fq 'root.adjustAlarmTarget("hours", wheelEvent)' "$TIMER"
grep -Fq 'root.adjustAlarmTarget("minutes", wheelEvent)' "$TIMER"
grep -Fq 'root.resetAlarmTargetMinutes()' "$TIMER"
grep -Fq 'acceptedButtons: Qt.LeftButton' "$TIMER"
grep -Fq 'acceptedButtons: Qt.LeftButton | Qt.MiddleButton' "$TIMER"


source "$ROOT/tests/lib/assertions.sh"
for file in "$SURFACE" "$ALARM_BUTTON" "$TIMER"; do qsw_assert_delimiter_balance "$file" 'Timer alarm button QML delimiter balance'; done
qsw_assert_section_count "$TIMER" 'id: alarmButtonsVisibility' 'id: timerList' 'TimerAlarmTimeButton {' 2 'both alarm time controls use TimerAlarmTimeButton'
qsw_assert_section_not_contains "$TIMER" 'id: alarmButtonsVisibility' 'id: timerList' 'Rectangle {' 'alarm controls do not duplicate Rectangle surface'
qsw_assert_section_not_contains "$TIMER" 'id: alarmButtonsVisibility' 'id: timerList' 'MouseArea {' 'alarm controls do not duplicate MouseArea interaction'
printf 'Timer alarm hour/minute controls use the shared hover surface; click, middle-click and wheel routes are present: OK\n'
