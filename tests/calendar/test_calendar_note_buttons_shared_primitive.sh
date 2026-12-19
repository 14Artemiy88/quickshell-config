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
qsw_assert_contains "$BUTTON" 'Button {'
qsw_assert_contains "$BUTTON" 'hoverEnabled: true'
qsw_assert_contains "$BUTTON" 'root.down ? root.pressedBackground : (root.hovered && root.hoverMode === "background" ? root.hoverColor : root.normalBackground)'
qsw_assert_contains "$BUTTON" 'root.hovered && root.hoverMode === "frame" ? root.hoverColor : root.outlineColor'
qsw_assert_contains "$BUTTON" 'text: root.text'
qsw_assert_contains "$BUTTON" 'width: root.availableWidth' 'button captions fill the available content width'
qsw_assert_contains "$BUTTON" 'height: root.availableHeight' 'button captions fill the available content height'
qsw_assert_count "$CALENDAR" 'Primitives.StyledTextButton {' 3 'three calendar editing actions use the shared button primitive'
qsw_assert_contains "$CALENDAR" 'iconText: "×"'
qsw_assert_contains "$CALENDAR" 'onClicked: root.closeNoteOverlay()'
for control_id in noteSaveButton noteDeleteButton calendarMarkButton; do
  qsw_assert_contains "$CALENDAR" "id: $control_id" "calendar action $control_id exists"
done
if grep -Eq '^[[:space:]]*Button[[:space:]]*\{' "$CALENDAR"; then
  echo 'CalendarWidget still contains a standalone Controls.Button' >&2
  exit 1
fi
for route in \
  'onClicked: root.saveCalendarNote()' \
  'onClicked: { root.noteDraft = ""; root.saveCalendarNote() }' \
  'onClicked: root.closeNoteOverlay()'; do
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
echo 'Calendar note edit/save/delete and shared close routes: OK'
