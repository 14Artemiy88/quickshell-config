#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/Dashboard.qml"
qsw_assert_section_contains "$QML" 'id: settingsButton' 'id: closeButton' 'root.keyboardNavigationActive = false'
qsw_assert_section_not_contains "$QML" 'id: settingsButton' 'id: closeButton' 'forceActiveFocus()'
qsw_assert_section_contains "$QML" 'id: settingsButton' 'id: closeButton' 'onActiveFocusChanged:'
qsw_assert_section_contains "$QML" 'id: settingsButton' 'id: closeButton' 'settingsMouse.containsMouse'
qsw_assert_section_contains "$QML" 'component InfoCard: Rectangle {' '// In Smart Editing, the fullscreen Dashboard surface' 'HoverHandler {'
qsw_assert_section_contains "$QML" 'component InfoCard: Rectangle {' '// In Smart Editing, the fullscreen Dashboard surface' 'id: cardHover'
qsw_assert_section_not_contains "$QML" 'component InfoCard: Rectangle {' '// In Smart Editing, the fullscreen Dashboard surface' 'forceActiveFocus()'
qsw_assert_section_not_contains "$QML" 'component InfoCard: Rectangle {' '// In Smart Editing, the fullscreen Dashboard surface' 'cardMouse'
printf 'Dashboard Settings icon and passive card pointer/focus behavior: PASS\n'
