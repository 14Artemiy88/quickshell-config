#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/CalendarWidget.qml"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 'root.compactPresentation ? 4 : 5' \
 'root.compactPresentation ? 23 : 25' \
 'root.compactPresentation ? 22 : 25' \
 'root.compactPresentation ? 27' \
 ': 30' \
 'root.compactPresentation ? 2' \
 ': 3' \
 'function gridCellCount()' \
 'columns: 7' \
 'onWheel:' \
 'root.shiftMonth(1)' \
 'root.shiftMonth(-1)' \
 'Qt.LeftButton | Qt.RightButton' \
 'root.openNoteEditor(parent.dateKey)' \
 'root.openNoteViewer(parent.dateKey)' \
 'function isCurrentMarkedDate(key)' \
 'CalendarNotes.setNote(key, text)'; do
 qsw_assert_contains "$FILE" "$needle" "calendar adaptive/preserved behavior: $needle"
done
qsw_assert_not_contains "$FILE" 'Config.calendarDayFontSize =' 'adaptive mode must not mutate user geometry settings'
qsw_assert_not_contains "$FILE" 'Config.calendarWeekdayFontSize =' 'adaptive mode must not mutate user geometry settings'
echo 'Calendar adaptive layout and preserved behavior: OK'
