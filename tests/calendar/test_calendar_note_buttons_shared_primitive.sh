#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CALENDAR="$ROOT/components/CalendarWidget.qml"
NOTES="$ROOT/services/CalendarNotes.qml"
BUTTON="$ROOT/components/primitives/StyledTextButton.qml"
CHECK="$ROOT/CHECK.sh"

for file in "$CALENDAR" "$NOTES" "$BUTTON"; do [[ -f "$file" ]] || { echo "missing $file" >&2; exit 1; }; done
qsw_assert_delimiter_balance "$CALENDAR" 'CalendarWidget QML delimiter balance'
qsw_assert_delimiter_balance "$NOTES" 'CalendarNotes QML delimiter balance'
qsw_assert_delimiter_balance "$BUTTON" 'StyledTextButton QML delimiter balance'
qsw_assert_contains "$CALENDAR" 'import "primitives" as Primitives'
qsw_assert_contains "$CALENDAR" 'Primitives.HoverIconButton {' 'the compact date-mark action uses the shared icon-button primitive'
qsw_assert_contains "$BUTTON" 'Button {'
qsw_assert_contains "$BUTTON" 'hoverEnabled: true'
qsw_assert_contains "$BUTTON" 'root.down ? root.pressedBackground : (root.hovered && root.hoverMode === "background" ? root.hoverColor : root.normalBackground)'
qsw_assert_contains "$BUTTON" 'root.hovered && root.hoverMode === "frame" ? root.hoverColor : root.outlineColor'
qsw_assert_contains "$BUTTON" 'text: root.text'
qsw_assert_contains "$BUTTON" 'width: root.availableWidth' 'button captions fill the available content width'
qsw_assert_contains "$BUTTON" 'height: root.availableHeight' 'button captions fill the available content height'
qsw_assert_count "$CALENDAR" 'Primitives.StyledTextButton {' 1 'only the Add timer disclosure remains a text button; confirmation actions use icon buttons'
qsw_assert_contains "$CALENDAR" 'iconText: "×"'
qsw_assert_contains "$CALENDAR" 'onClicked: root.closeNoteOverlay()'
for control_id in noteSaveButton noteDeleteButton calendarMarkButton noteOverlayCloseButton; do
  qsw_assert_contains "$CALENDAR" "id: $control_id" "calendar action $control_id exists"
done
if grep -Eq '^[[:space:]]*Button[[:space:]]*\{' "$CALENDAR"; then
  echo 'CalendarWidget still contains a standalone Controls.Button' >&2
  exit 1
fi
for route in \
  'onClicked: root.saveCalendarNote()' \
  'onClicked: { root.noteDraft = ""; noteArea.text = ""; root.saveCalendarNote() }' \
  'onClicked: root.closeNoteOverlay()' \
  'onClicked: root.submitCalendarTimer()' \
  'onClicked: root.removeCalendarTimerForm()'; do
  qsw_assert_contains "$CALENDAR" "$route" 'calendar note action route'
done
qsw_assert_contains "$CALENDAR" 'mouse.button === Qt.RightButton'
qsw_assert_contains "$CALENDAR" 'root.openNoteEditor(parent.dateKey)'
qsw_assert_contains "$CALENDAR" 'mouse.button === Qt.LeftButton'
qsw_assert_contains "$CALENDAR" 'root.openNoteViewer(parent.dateKey)'
qsw_assert_contains "$NOTES" 'Quickshell.shellDir + "/scripts/calendar_notes"'
qsw_assert_contains "$NOTES" '"set"'
qsw_assert_contains "$CALENDAR" 'CalendarNotes.setNote(key, text)'
qsw_assert_not_contains "$CALENDAR" 'contentItem: Text {' 'calendar button text styling must remain in the shared primitive'
qsw_assert_contains "$CHECK" 'test_calendar_note_buttons_shared_primitive.sh'
qsw_assert_contains "$CALENDAR" 'id: noteOverlayCloseButton' 'the title-bar close control is the single cancel/close affordance'
qsw_assert_contains "$CALENDAR" 'id: calendarMarkButton' 'the date-mark action remains present as a compact icon button'
qsw_assert_contains "$CALENDAR" 'toolTipText: root.timerEditingEventId.length > 0' 'timer delete icon communicates delete versus discard draft'
qsw_assert_contains "$CALENDAR" 'iconText: "\uf1f8"' 'timer delete action is rendered with the shared icon-button primitive'
qsw_assert_contains "$CALENDAR" 'width: root.noteOverlayMode === "edit" ? 26 : 0' 'date-mark icon shares the note action row instead of consuming a full row'
qsw_assert_contains "$CALENDAR" 'toolTipText: root.isCalendarDateMarked(root.noteDialogDate) ? "Снять отметку дня" : "Отметить день"' 'the date-mark icon retains a state-aware accessible tooltip'
qsw_assert_contains "$CALENDAR" 'noteSaveButton.width - calendarMarkButton.width - noteDeleteButton.width - 9' 'note heading reserves one inline slot for mark-day beside save and delete'
note_actions="$(sed -n '/id: noteSaveButton/,/id: noteDeleteButton/p' "$CALENDAR")"
grep -Fq 'id: calendarMarkButton' <<< "$note_actions" || { echo 'mark-day icon is not placed between note save and delete actions' >&2; exit 1; }
qsw_assert_contains "$CALENDAR" 'iconText: "✓"' 'timer confirmation uses the established check glyph'
qsw_assert_contains "$CALENDAR" 'iconFontFamily: Config.settingsFont' 'timer confirmation uses the same icon font as existing Timer save actions'
qsw_assert_contains "$CALENDAR" 'hoverMode: "frame"' 'timer confirmation button has a resting frame and frame-hover feedback'
qsw_assert_contains "$CALENDAR" 'hoverColor: Config.accent' 'timer confirmation frame uses the active theme accent on hover'
echo 'Calendar note and timer edit/save/delete routes use shared controls: OK'
