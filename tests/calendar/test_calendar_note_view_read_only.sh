#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CALENDAR="$ROOT/components/CalendarWidget.qml"
CHECK="$ROOT/CHECK.sh"

[[ -s "$CALENDAR" ]] || { echo 'CalendarWidget.qml is missing' >&2; exit 1; }

# LMB opens the read-only view for a note or scheduled timer; RMB remains the edit path.
qsw_assert_contains "$CALENDAR" 'if (mouse.button === Qt.RightButton)' 'right-click is explicitly distinguished'
qsw_assert_contains "$CALENDAR" 'root.openNoteEditor(parent.dateKey)' 'right-click opens the note editor'
qsw_assert_contains "$CALENDAR" 'else if (mouse.button === Qt.LeftButton)' 'left-click is explicitly distinguished'
qsw_assert_contains "$CALENDAR" 'root.openNoteViewer(parent.dateKey)' 'left-click opens the read-only event viewer'
qsw_assert_contains "$CALENDAR" 'if (!root.hasCalendarEventForDate(key)) return' 'viewer opens for notes or scheduled timer events'
qsw_assert_contains "$CALENDAR" 'readOnly: root.noteOverlayMode === "view"' 'viewer text is read-only'
qsw_assert_contains "$CALENDAR" 'activeFocusOnPress: root.noteOverlayMode === "edit"' 'viewer clicks cannot enter text-edit focus'

# All mutating controls are restricted to the right-click editor.
qsw_assert_contains "$CALENDAR" 'visible: root.noteOverlayMode === "edit"' 'mark/save/delete controls are edit-only'
qsw_assert_contains "$CALENDAR" 'id: calendarMarkButton' 'mark-day action has one compact control'
qsw_assert_contains "$CALENDAR" 'width: root.noteOverlayMode === "edit" ? 26 : 0' 'mark-day action occupies only a compact note-action-row icon slot'
qsw_assert_contains "$CALENDAR" 'toolTipText: root.isCalendarDateMarked(root.noteDialogDate) ? "Снять отметку дня" : "Отметить день"' 'icon-only mark-day action communicates its current state through the tooltip'
qsw_assert_contains "$CALENDAR" 'Primitives.HoverIconButton {' 'mark-day action remains keyboard-accessible through the shared icon button primitive'
qsw_assert_contains "$CALENDAR" 'visible: root.noteOverlayMode === "edit" && root.hasNoteForDate(root.noteDialogDate)' 'note deletion is shown only in edit mode for an existing saved note'
qsw_assert_contains "$CALENDAR" 'root.timerEventsForDate(root.noteDialogDate)' 'the date viewer also shows one-time timer events'
qsw_assert_not_contains "$CALENDAR" 'noteEditButton' 'viewer has no Edit action'
qsw_assert_not_contains "$CALENDAR" 'noteCloseButton' 'viewer has no redundant bottom Close action'
qsw_assert_not_contains "$CALENDAR" 'noteCancelButton' 'header close is the single cancel action'
qsw_assert_not_contains "$CALENDAR" 'Отметка отпуска / события' 'redundant mark-day helper label is removed'
qsw_assert_not_contains "$CALENDAR" 'День отмечен цветом' 'redundant mark-day status label is removed'
qsw_assert_not_contains "$CALENDAR" 'root.openNoteEditor(root.noteDialogDate)' 'viewer cannot switch into editing'
qsw_assert_contains "$CALENDAR" 'id: noteOverlayCloseButton' 'both modes close through the title-bar control'
qsw_assert_contains "$CHECK" 'test_calendar_note_view_read_only.sh' 'read-only viewer regression is registered'
qsw_assert_delimiter_balance "$CALENDAR" 'CalendarWidget QML delimiters'

printf 'Calendar LMB read-only event viewer, RMB note/timer editing, and compact mark-day control: OK\n'
