#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
DIR="$ROOT/components/settings/primitives"
fail() { printf 'Settings shared primitive contracts: FAIL: %s\n' "$*" >&2; exit 1; }

count="$(find "$DIR" -maxdepth 1 -type f -name '*.qml' -print | wc -l | tr -d ' ')"
[[ "$count" == 24 ]] || fail "expected 24 shared Settings primitives, found $count"

qsw_assert_contains "$DIR/SettingsHotkeyEditor.qml" 'signal assignRequested(string actionId)' 'shared hotkey primitive exposes an assign action'
qsw_assert_contains "$DIR/SettingsHotkeyEditor.qml" 'signal resetRequested(string actionId)' 'shared hotkey primitive exposes a reset action'
qsw_assert_contains "$DIR/SettingsRow.qml" 'default property alias controlData' 'SettingsRow exposes a shared control slot'
qsw_assert_contains "$DIR/SettingsRow.qml" 'SettingsLabel {' 'SettingsRow delegates labels to SettingsLabel'
qsw_assert_contains "$DIR/SettingsRow.qml" 'settingsSearchRowLabel' 'SettingsRow exposes label context to searchable children'
qsw_assert_contains "$DIR/SettingsGroup.qml" 'property real borderWidth: Config.frameBorderWidth' 'SettingsGroup follows global frame thickness by default'
qsw_assert_contains "$DIR/SettingsGroup.qml" 'SettingsSearchHighlight {' 'SettingsGroup uses the shared search highlight'
qsw_assert_contains "$DIR/SettingsDescription.qml" 'Config.settingsShowDescriptions' 'descriptions obey the global preference'
qsw_assert_contains "$DIR/SettingsSortOrder.qml" 'Primitives.DragReorderHandle {' 'sort order reuses the shared drag-reorder primitive'
qsw_assert_contains "$DIR/SettingsSortOrder.qml" 'function normalizedOrderIds()' 'sort order normalizes stored item identities'

for name in SettingsSaveButton SettingsResetButton; do
    file="$DIR/$name.qml"
    qsw_assert_contains "$file" 'SettingsButton {' "$name delegates to SettingsButton"
    qsw_assert_contains "$file" 'actionAvailable' "$name exposes scoped availability"
    qsw_assert_contains "$file" 'onClicked: root.clicked()' "$name forwards the click signal"
done
qsw_assert_contains "$DIR/SettingsTextField.qml" 'SettingsInputField {' 'SettingsTextField specializes the shared input primitive'
for name in SettingsCheckBox SettingsComboBox SettingsNumberField SettingsColorField SettingsFontField; do
    qsw_assert_contains "$DIR/$name.qml" 'settingsSearchId' "$name retains stable search identity support"
done
for name in SettingsAnimationGroup SettingsAnimationCurveControl SettingsNavigationFolder SettingsSubTab SettingsTabBase SettingsScrollBar; do
    [[ -f "$DIR/$name.qml" ]] || fail "$name remains an explicit domain primitive"
done
[[ ! -d "$ROOT/docs" ]] || fail 'development-only audit documents must not be part of the project archive'
echo 'Settings shared primitive contracts: PASS'
