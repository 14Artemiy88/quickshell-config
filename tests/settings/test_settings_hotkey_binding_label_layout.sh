#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SECTION="$ROOT/components/settings/sections/SettingsHotkeysSection.qml"
ROWS="$ROOT/components/settings/sections/HotkeyActionRows.qml"
EDITOR="$ROOT/components/settings/primitives/SettingsHotkeyEditor.qml"
qsw_assert_regex_count "$SECTION" 'showFrame: true' 10 'all hotkey action groups retain visual frames'
qsw_assert_regex_count "$SECTION" 'settingsSearchSubTabIndex: [0-3]' 10 'hotkey frames route search to their parent subtab'
for fragment in \
  'delegate: SettingsHotkeyEditor {' \
  'sequence: root.controller ? root.controller.currentSequence(modelData.id) : ""' \
  'recording: root.controller && root.controller.recordingActionId === modelData.id' \
  'actionId: modelData.id' \
  'actionLabel: modelData.label'; do
  qsw_assert_contains "$ROWS" "$fragment" "hotkey list adapter missing: $fragment"
done
qsw_assert_not_contains "$ROWS" 'SettingsButton {' 'single-row controls live in the dedicated primitive'
qsw_assert_not_contains "$ROWS" 'SettingsRow {' 'single-row layout lives in the dedicated primitive'
for fragment in \
  'onClicked: root.assignRequested(root.actionId)' \
  '// Preserve the established action/assign/clear/reset/chord columns.' \
  'onClicked: root.clearRequested(root.actionId)' \
  'tooltip: "Очистить сочетание"' \
  'onClicked: root.resetRequested(root.actionId)' \
  'tooltip: "Сбросить к сочетанию по умолчанию"' \
  'text: root.sequenceLabel' \
  'String(root.backendState.message || "").length > 0'; do
  qsw_assert_contains "$EDITOR" "$fragment" "shared hotkey editor control missing: $fragment"
done
qsw_assert_not_contains "$EDITOR" 'height: visible ? implicitHeight : 0' 'wrapped backend status text must not bind height back to implicitHeight'
qsw_assert_contains "$EDITOR" 'wrapMode: Text.WordWrap' 'backend status message keeps word wrapping'
qsw_assert_contains "$EDITOR" 'maximumLineCount: 2' 'backend status message remains bounded to two lines'
qsw_assert_before "$EDITOR" 'onClicked: root.assignRequested(root.actionId)' '// Preserve the established action/assign/clear/reset/chord columns.' 'assign button precedes preserved column slot'
qsw_assert_before "$EDITOR" '// Preserve the established action/assign/clear/reset/chord columns.' 'tooltip: "Очистить сочетание"' 'column slot precedes clear control'
qsw_assert_before "$EDITOR" 'tooltip: "Очистить сочетание"' 'tooltip: "Сбросить к сочетанию по умолчанию"' 'clear control precedes reset'
qsw_assert_before "$EDITOR" 'tooltip: "Сбросить к сочетанию по умолчанию"' 'text: root.sequenceLabel' 'chord label follows controls'
qsw_assert_before "$EDITOR" 'width: 78' 'elide: Text.ElideRight' 'active chord label width precedes elision'
qsw_assert_before "$EDITOR" 'labelElide: Text.ElideRight' 'label: root.actionLabel' 'long action names are elided'
qsw_assert_contains "$SECTION" 'HotkeyActionRows {' 'hotkey groups use the shared list adapter'
qsw_assert_contains "$SECTION" 'controller: root' 'logical frame passes its controller'
qsw_assert_contains "$EDITOR" 'property string actionId: ""' 'primitive exposes the registered action identity'
qsw_assert_contains "$EDITOR" 'property string actionLabel: ""' 'primitive exposes the display label'
qsw_assert_contains "$EDITOR" 'property string sequence: ""' 'primitive receives the current sequence'
qsw_assert_contains "$EDITOR" 'signal assignRequested(string actionId)' 'primitive emits assignment requests'
qsw_assert_contains "$EDITOR" 'signal clearRequested(string actionId)' 'primitive emits clear requests'
qsw_assert_contains "$EDITOR" 'signal resetRequested(string actionId)' 'primitive emits reset requests'
echo 'Hotkey primitive: stable row positions, bounded labels, backend status and shared-controller routing: PASS'
