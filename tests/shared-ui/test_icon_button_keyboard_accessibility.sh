#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PRIMITIVE="$ROOT/components/primitives/HoverIconButton.qml"
SURFACE="$ROOT/components/primitives/HoverButtonSurface.qml"
CHECK="$ROOT/CHECK.sh"
source "$ROOT/tests/lib/assertions.sh"
for file in "$PRIMITIVE" "$SURFACE" "$CHECK"; do [[ -f "$file" ]] || { echo "Missing $file" >&2; exit 1; }; done
for token in 'activeFocusOnTab: root.interactionEnabled && root.visible' 'Accessible.role: Accessible.Button' 'Accessible.name: root.accessibleName.trim() !== "" ? root.accessibleName : root.toolTipText' 'event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space' 'event.accepted = true' 'root.clicked()' 'keyboardFocused: root.activeFocus'; do qsw_assert_contains "$PRIMITIVE" "$token"; done
for token in 'property bool keyboardFocused: false' 'border.width: root.keyboardFocused ? 2' 'root.hovered || root.keyboardFocused'; do qsw_assert_contains "$SURFACE" "$token"; done
for file in "$ROOT/components/CalendarWidget.qml" "$ROOT/components/Player.qml" "$ROOT/components/TimerOptions.qml"; do
    qsw_assert_all_brace_blocks_contain "$file" 'Primitives.HoverIconButton {' 'accessibleName:' "${file##*/} direct icon buttons have accessible names"
done
ADAPTER="$ROOT/components/mopidy/MopidyHoverIcon.qml"
qsw_assert_contains "$ADAPTER" 'property string accessibleName: ""'
qsw_assert_contains "$ADAPTER" 'accessibleName: root.accessibleName'
MOPIDY_COUNT="$(grep -RohF 'MopidyHoverIcon {' "$ROOT/components/mopidy" --include='*.qml' | wc -l)"
[[ "$MOPIDY_COUNT" -ge 10 ]] || { echo "Expected at least 10 Mopidy icon controls, found $MOPIDY_COUNT" >&2; exit 1; }
while IFS= read -r -d '' file; do
    if grep -Fq 'MopidyHoverIcon {' "$file"; then
        qsw_assert_all_brace_blocks_contain "$file" 'MopidyHoverIcon {' 'accessibleName:' "${file##*/} Mopidy icon consumers have accessible names"
    fi
done < <(find "$ROOT/components/mopidy" -maxdepth 1 -name '*.qml' -print0)
CALENDAR="$ROOT/components/CalendarWidget.qml"; PLAYER="$ROOT/components/Player.qml"; TIMER="$ROOT/components/TimerOptions.qml"
for token in 'onClicked: root.shiftMonth(-1)' 'onClicked: root.shiftMonth(1)' 'root.closeNoteOverlay()'; do qsw_assert_contains "$CALENDAR" "$token"; done
qsw_assert_contains "$PLAYER" '"next", root.player.player || ""'
for token in 'root.saveDuration()' 'root.closeDurationEditor()' 'root.saveColor()' 'root.closeColorEditor()' '"Приостановить или продолжить таймер"' '"Перезапустить таймер"'; do qsw_assert_contains "$TIMER" "$token"; done
qsw_assert_contains "$CHECK" 'test_icon_button_keyboard_accessibility.sh'
printf 'Icon button accessibility labels: %s Mopidy adapter instances + all direct consumers: OK\n' "$MOPIDY_COUNT"
