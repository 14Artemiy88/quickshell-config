#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
EDITOR="$ROOT/components/settings/primitives/SettingsHotkeyEditor.qml"
ROWS="$ROOT/components/settings/sections/HotkeyActionRows.qml"
SECTION="$ROOT/components/settings/sections/SettingsHotkeysSection.qml"
for token in \
  'property string actionId: ""' \
  'property string actionLabel: ""' \
  'property string sequence: ""' \
  'property bool recording: false' \
  'property bool hasOverride: false' \
  'property var backendState: ({ state: "", message: "" })' \
  'property color backendStatusColor: Config.textMuted' \
  'signal assignRequested(string actionId)' \
  'signal clearRequested(string actionId)' \
  'signal resetRequested(string actionId)' \
  'onClicked: root.assignRequested(root.actionId)' \
  'onClicked: root.clearRequested(root.actionId)' \
  'onClicked: root.resetRequested(root.actionId)' \
  'text: root.sequenceLabel' \
  'maximumLineCount: 2'; do
  qsw_assert_contains "$EDITOR" "$token" "SettingsHotkeyEditor contract: $token"
done
qsw_assert_delimiter_balance "$EDITOR" 'SettingsHotkeyEditor delimiter balance'
qsw_assert_delimiter_balance "$ROWS" 'HotkeyActionRows delimiter balance'
qsw_assert_contains "$ROWS" 'model: HotkeyRegistry.actionsForIds(root.actionIds)' 'registry supplies only known actions'
qsw_assert_contains "$ROWS" 'delegate: SettingsHotkeyEditor {' 'list delegates each action to the primitive'
qsw_assert_not_contains "$EDITOR" 'Keys.onPressed' 'keyboard capture remains centralized in page controller'
qsw_assert_not_contains "$EDITOR" 'controller.' 'primitive is not coupled to the page controller API'
qsw_assert_not_contains "$EDITOR" 'Config.hotkeyBindings =' 'primitive does not mutate global settings directly'
qsw_assert_contains "$SECTION" 'function handleCapturedKey(event)' 'page controller retains the one active key-capture path'
qsw_assert_contains "$SECTION" 'function applySequence(actionId, sequence)' 'page controller retains validation and persistence'
qsw_assert_contains "$ROWS" 'onAssignRequested: function(actionId)' 'list adapter routes primitive assignment signal to controller'
qsw_assert_contains "$ROWS" 'onClearRequested: function(actionId)' 'list adapter routes primitive clear signal to controller'
qsw_assert_contains "$ROWS" 'onResetRequested: function(actionId)' 'list adapter routes primitive reset signal to controller'
qsw_assert_contains "$SECTION" 'root.settings.save()' 'successful bindings persist through established settings API'
qsw_assert_count "$ROWS" 'SettingsHotkeyEditor {' 1 'one reusable hotkey primitive per repeated action'
echo 'Settings hotkey editor primitive and centralized capture/persistence contract: PASS'
