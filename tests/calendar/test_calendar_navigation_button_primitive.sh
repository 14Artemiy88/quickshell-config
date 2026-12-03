#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CALENDAR="$ROOT/components/CalendarWidget.qml"
ICON_BUTTON="$ROOT/components/primitives/HoverIconButton.qml"
CHECK="$ROOT/CHECK.sh"
qsw_assert_contains "$ICON_BUTTON" 'property int cursorShape: Qt.PointingHandCursor'
qsw_assert_contains "$ICON_BUTTON" 'cursorShape: root.cursorShape'
qsw_assert_contains "$ICON_BUTTON" 'color: root.hovered && root.hoverMode === "text" ? root.hoverColor : root.baseColor'
qsw_assert_section_count "$CALENDAR" 'height: root.effectiveCalendarTitleHeight' 'model: root.names' 'Primitives.HoverIconButton {' 2 'month navigation uses exactly two shared icon buttons'
qsw_assert_section_count "$CALENDAR" 'height: root.effectiveCalendarTitleHeight' 'model: root.names' 'cursorShape: Qt.PointingHandCursor' 2
qsw_assert_section_count "$CALENDAR" 'height: root.effectiveCalendarTitleHeight' 'model: root.names' 'hoverMode: "text"' 2
qsw_assert_section_count "$CALENDAR" 'height: root.effectiveCalendarTitleHeight' 'model: root.names' 'hoverColor: Config.accent' 2
for fragment in 'iconText: Config.calendarPreviousIcon' 'iconText: Config.calendarNextIcon' 'iconSize: Config.calendarPreviousSize' 'iconSize: Config.calendarNextSize' 'iconX: Config.calendarPreviousX' 'iconX: Config.calendarNextX' 'iconY: Config.calendarArrowY' 'iconFontFamily: Config.font' 'onClicked: root.shiftMonth(-1)' 'onClicked: root.shiftMonth(1)'; do qsw_assert_section_contains "$CALENDAR" 'height: root.effectiveCalendarTitleHeight' 'model: root.names' "$fragment"; done
qsw_assert_section_not_contains "$CALENDAR" 'height: root.effectiveCalendarTitleHeight' 'model: root.names' 'MouseArea {'
qsw_assert_contains "$CHECK" 'test_calendar_navigation_button_primitive.sh'
qsw_assert_delimiter_balance "$CALENDAR" 'CalendarWidget delimiter balance'
qsw_assert_delimiter_balance "$ICON_BUTTON" 'HoverIconButton delimiter balance'
printf 'Calendar month navigation shared icon buttons and hover feedback: OK\n'
