#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PRIMITIVES="$ROOT/components/settings/primitives"
LABEL="$PRIMITIVES/SettingsLabel.qml"
source "$ROOT/tests/lib/assertions.sh"
test -f "$LABEL" || { echo 'shared SettingsLabel primitive is missing' >&2; exit 1; }
for needle in \
 'font.family: Config.settingsFont' \
 'font.pixelSize: Config.settingsUiSize(root.settingsFontSize)' \
 'property real settingsFontSize: 11' \
 'color: root.enabled ? Config.text : Config.textMuted' \
 'verticalAlignment: Text.AlignVCenter'; do
 qsw_assert_contains "$LABEL" "$needle" "SettingsLabel typography contract: $needle"
done
qsw_assert_contains "$LABEL" 'Text {' 'SettingsLabel remains Text-based'
qsw_assert_contains "$PRIMITIVES/SettingsRow.qml" 'SettingsLabel {' 'SettingsRow reuses SettingsLabel'
for file in SettingsNumberField.qml SettingsColorField.qml SettingsFontField.qml SettingsCheckBox.qml; do
 qsw_assert_contains "$PRIMITIVES/$file" 'SettingsLabel {' "$file reuses shared label"
done
for file in SettingsNumberField.qml SettingsColorField.qml SettingsFontField.qml; do
 qsw_assert_contains "$PRIMITIVES/$file" 'property string settingsSearchLabel' "$file keeps search metadata"
 qsw_assert_contains "$PRIMITIVES/$file" 'SettingsInputField {' "$file keeps editable input wrapper"
done
echo 'SettingsLabel primitive: shared by row and field controls: OK'
