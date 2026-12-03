#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/Dashboard.qml"

for id in compactMediaSeekTrack wideMediaSeekTrack; do
    qsw_assert_section_contains "$QML" "id: $id" 'MouseArea {' 'readonly property bool handlesSeekKeys: true' "$id handles seek keys"
    qsw_assert_section_contains "$QML" "id: $id" 'MouseArea {' 'activeFocusOnTab: visible && enabled' "$id participates in tab focus"
    qsw_assert_section_contains "$QML" "id: $id" 'MouseArea {' 'Accessible.role: Accessible.Slider' "$id exposes slider role"
    qsw_assert_section_contains "$QML" "id: $id" 'MouseArea {' 'Accessible.name: "Позиция воспроизведения"' "$id exposes localized accessible name"
    qsw_assert_section_contains "$QML" "id: $id" 'MouseArea {' 'Accessible.focusable: enabled' "$id follows enabled state for accessibility"
    qsw_assert_section_contains "$QML" "id: $id" 'MouseArea {' 'readonly property int value: infoCard.mediaProgressPercent' "$id exposes current progress value"
    qsw_assert_section_contains "$QML" "id: $id" 'MouseArea {' 'readonly property int minimumValue: 0' "$id exposes minimum value"
    qsw_assert_section_contains "$QML" "id: $id" 'MouseArea {' 'readonly property int maximumValue: 100' "$id exposes maximum value"
    qsw_assert_section_contains "$QML" "id: $id" 'MouseArea {' 'readonly property int stepSize: 5' "$id exposes step size"
    qsw_assert_section_contains "$QML" "id: $id" 'MouseArea {' 'Accessible.onIncreaseAction: root.seekDashboardMediaByStep(5)' "$id exposes accessible increase action"
    qsw_assert_section_contains "$QML" "id: $id" 'MouseArea {' 'Accessible.onDecreaseAction: root.seekDashboardMediaByStep(-5)' "$id exposes accessible decrease action"
    qsw_assert_section_contains "$QML" "id: $id" 'MouseArea {' 'Component.onCompleted: root.registerNavigationTarget(' "$id registers keyboard navigation"
    qsw_assert_section_contains "$QML" "id: $id" 'MouseArea {' 'Component.onDestruction: root.unregisterNavigationTarget(' "$id unregisters keyboard navigation"
    qsw_assert_section_contains "$QML" "id: $id" 'MouseArea {' 'root.setNavigationTargetFocused(' "$id reports focus acquisition"
    qsw_assert_section_contains "$QML" "id: $id" 'MouseArea {' 'root.releaseNavigationTargetFocus(' "$id reports focus release"
    for key in Left Right Home End; do
        qsw_assert_section_contains "$QML" "id: $id" 'MouseArea {' "Qt.Key_$key" "$id handles $key"
    done
    qsw_assert_section_contains "$QML" "id: $id" 'MouseArea {' 'border.width: ' "$id has focus border width"
    qsw_assert_section_contains "$QML" "id: $id" 'MouseArea {' 'activeFocus ? 2 : 0' "$id highlights keyboard focus"
done

qsw_assert_section_contains "$QML" 'function seekDashboardMediaByStep(' '// The shared Player payload stores' 'root.mediaSeekSupported' 'keyboard seek validates support'
qsw_assert_section_contains "$QML" 'function seekDashboardMediaByStep(' '// The shared Player payload stores' 'isFinite(current)' 'keyboard seek validates current percentage'
qsw_assert_section_contains "$QML" 'function seekDashboardMediaByStep(' '// The shared Player payload stores' 'isFinite(delta)' 'keyboard seek validates step'
qsw_assert_section_contains "$QML" 'function seekDashboardMediaByStep(' '// The shared Player payload stores' 'root.seekDashboardMediaToPercent(current + delta)' 'keyboard seek reuses bounded seek route'

qsw_assert_section_contains "$QML" '// The drawer is the invisible keyboard entry point' 'Behavior on x' 'focusedTarget.handlesSeekKeys === true' 'drawer recognizes slider-owned keys'
qsw_assert_section_contains "$QML" '// The drawer is the invisible keyboard entry point' 'Behavior on x' 'event.key === Qt.Key_Left' 'drawer detects Left key'
qsw_assert_section_contains "$QML" '// The drawer is the invisible keyboard entry point' 'Behavior on x' 'event.key === Qt.Key_Home' 'drawer detects Home key'
qsw_assert_section_contains "$QML" '// The drawer is the invisible keyboard entry point' 'Behavior on x' 'if (seekTargetOwnsKey || reorderTargetOwnsKey)' 'drawer yields keys to seek/reorder targets'
qsw_assert_section_contains "$QML" '// The drawer is the invisible keyboard entry point' 'Behavior on x' 'return' 'drawer stops handling key after target ownership'

echo 'Dashboard Media keyboard/accessibility seek controls: PASS'
