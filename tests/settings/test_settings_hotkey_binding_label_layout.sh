#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SECTION="$ROOT/components/settings/sections/SettingsHotkeysSection.qml"
ROWS="$ROOT/components/settings/sections/HotkeyActionRows.qml"
qsw_assert_regex_count "$SECTION" 'showFrame: true' 9 'all hotkey action groups retain visual frames'
qsw_assert_regex_count "$SECTION" 'settingsSearchSubTabIndex: [0-2]' 9 'all frames route search to their parent subtab'
for fragment in \
  'onClicked: if (root.controller) root.controller.toggleRecording(modelData.id)' \
  '// Preserve the established action/assign/clear/reset/chord columns.' \
  'tooltip: "Очистить сочетание"' \
  'tooltip: "Сбросить к сочетанию по умолчанию"' \
  'text: root.controller ? root.controller.sequenceLabel(modelData.id)'; do
  qsw_assert_contains "$ROWS" "$fragment" "shared row control missing: $fragment"
done
qsw_assert_before "$ROWS" 'onClicked: if (root.controller) root.controller.toggleRecording(modelData.id)' '// Preserve the established action/assign/clear/reset/chord columns.' 'assign button precedes preserved column slot'
qsw_assert_before "$ROWS" '// Preserve the established action/assign/clear/reset/chord columns.' 'tooltip: "Очистить сочетание"' 'column slot precedes clear control'
qsw_assert_before "$ROWS" 'tooltip: "Очистить сочетание"' 'tooltip: "Сбросить к сочетанию по умолчанию"' 'clear control precedes reset'
qsw_assert_before "$ROWS" 'tooltip: "Сбросить к сочетанию по умолчанию"' 'text: root.controller ? root.controller.sequenceLabel(modelData.id)' 'chord label follows controls'
qsw_assert_section_contains "$ROWS" 'width: 78' 'SettingsButton {' 'height: 28' 'spacer preserves clear/reset columns'
qsw_assert_before "$ROWS" 'labelElide: Text.ElideRight' 'label: modelData.label' 'long action names are elided'
qsw_assert_before "$ROWS" 'width: 78' 'elide: Text.ElideRight' 'active chord label remains bounded'
qsw_assert_contains "$SECTION" 'HotkeyActionRows {' 'shared row component is used'
qsw_assert_contains "$SECTION" 'controller: root' 'logical frame passes its controller'
echo 'Hotkey frames in subtabs: stable row control positions, bounded labels and search routing: PASS'
