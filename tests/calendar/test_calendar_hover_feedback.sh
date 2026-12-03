#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CALENDAR="$ROOT/components/CalendarWidget.qml"
NAV_TEST="$ROOT/tests/calendar/test_calendar_navigation_button_primitive.sh"
PRESENTATION="$ROOT/js/calendar/CalendarDatePresentation.js"
CHECK="$ROOT/CHECK.sh"
test -f "$CALENDAR"
test -f "$NAV_TEST"
# Dates in the visible month and adjacent-month cells show hover feedback; adjacent
# dates keep their configured base color when not hovered.
grep -Fq 'color: dayMouse.containsMouse' "$CALENDAR"
grep -Fq 'color: root.calendarDayTextColor(parent.dateKey, parent.day, dayMouse.containsMouse)' "$CALENDAR"
grep -Fq 'return CalendarDatePresentation.calendarDayTextColor(Config, root, key, day, hovered)' "$CALENDAR"
grep -Fq 'if (hovered) return config.accent' "$PRESENTATION"
grep -Fq 'color: dayMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.07) : Config.transparent' "$CALENDAR"

source "$ROOT/tests/lib/assertions.sh"
calendar="$ROOT/components/CalendarWidget.qml"; check="$ROOT/CHECK.sh"
qsw_assert_contains "$calendar" 'color: root.calendarDayTextColor(parent.dateKey, parent.day, dayMouse.containsMouse)' 'day text hover binding'
qsw_assert_contains "$calendar" 'return CalendarDatePresentation.calendarDayTextColor(Config, root, key, day, hovered)' 'calendar hover policy delegation'
qsw_assert_contains "$PRESENTATION" 'if (hovered) return config.accent' 'accent hover feedback'
qsw_assert_contains "$calendar" 'onClicked: function(mouse)' 'mouse click handler'
qsw_assert_contains "$calendar" 'root.openNoteEditor(parent.dateKey)' 'note editor action'
qsw_assert_contains "$calendar" 'root.openNoteViewer(parent.dateKey)' 'note viewer action'
qsw_assert_contains "$check" 'test_calendar_hover_feedback.sh' 'CHECK registration'
echo 'Calendar date-number hover and note click semantics: OK'

bash "$NAV_TEST"
echo 'Calendar hover feedback test: OK'
