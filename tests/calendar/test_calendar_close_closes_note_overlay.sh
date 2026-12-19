#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CALENDAR="$ROOT/components/CalendarWidget.qml"
SHELL_QML="$ROOT/shell.qml"
CHECK="$ROOT/CHECK.sh"

for file in "$CALENDAR" "$SHELL_QML" "$CHECK"; do
    [[ -s "$file" ]] || { printf 'Calendar close-overlay: missing %s\n' "$file" >&2; exit 1; }
done

qsw_assert_contains "$CALENDAR" 'onOpenChanged: {' 'CalendarWidget observes its owning surface state'
qsw_assert_contains "$CALENDAR" 'if (!root.open)' 'hiding the calendar triggers overlay cleanup'
qsw_assert_contains "$CALENDAR" 'root.closeNoteOverlay()' 'calendar close reuses the single note-overlay cleanup path'
qsw_assert_contains "$CALENDAR" 'function closeNoteOverlay()' 'note overlay has one cleanup function'
qsw_assert_contains "$CALENDAR" 'root.noteOverlayMode = ""' 'close clears edit/view mode and keyboard focus eligibility'
qsw_assert_contains "$CALENDAR" 'root.noteDialogDate = ""' 'close clears the selected dialog date'
qsw_assert_contains "$CALENDAR" 'root.noteDraft = ""' 'close discards the unsaved overlay draft consistently with Cancel'
qsw_assert_contains "$CALENDAR" 'if (noteArea)' 'cleanup safely handles initialization before the TextArea exists'
qsw_assert_contains "$SHELL_QML" 'open: Settings.calendar && (shell.calendarVisible || Config.calendarAlwaysVisible)' 'CalendarWidget receives the effective visibility and enabled state'
qsw_assert_not_contains "$SHELL_QML" 'CalendarWidget { id: calendarNotesWidget; anchors.fill: parent; date: clock.now; open: true }' 'CalendarWidget no longer remains logically open while its host is hidden'
qsw_assert_count "$CHECK" 'run_test "$ROOT/tests/calendar/test_calendar_close_closes_note_overlay.sh"' 1 'calendar close-overlay regression test is registered exactly once'
qsw_assert_delimiter_balance "$CALENDAR" 'CalendarWidget QML delimiters'
qsw_assert_delimiter_balance "$SHELL_QML" 'shell calendar visibility wiring delimiters'

printf 'Calendar hide/disable closes note viewer/editor and clears keyboard-focus state: OK\n'
