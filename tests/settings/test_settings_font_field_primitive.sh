#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FIELD="$ROOT/components/settings/primitives/SettingsFontField.qml"
SECTION="$ROOT/components/settings/sections/SettingsNetworkSection.qml"
for file in "$FIELD" "$SECTION"; do test -f "$file"; done

# The reusable font primitive is a text field with a dedicated system-font reset.
grep -Fq 'SettingsInputField {' "$FIELD"
grep -Fq 'SettingsResetButton {' "$FIELD"
grep -Fq 'placeholderText: root.placeholderText' "$FIELD"
grep -Fq 'property string placeholderText: "Системный шрифт"' "$FIELD"
grep -Fq 'actionAvailable: root.normalizedFamily(root.value) !== ""' "$FIELD"
grep -Fq 'onClicked: root.commit("")' "$FIELD"
grep -Fq 'targetObject[root.targetProperty] = family' "$FIELD"
grep -Fq 'property string lastCommittedValue: ""' "$FIELD"
grep -Fq 'property bool initialized: false' "$FIELD"
grep -Fq 'if (!root.initialized) return' "$FIELD"
grep -Fq 'field.text = next' "$FIELD"
grep -Fq 'root.lastCommittedValue = next' "$FIELD"
grep -Fq 'property string draftValue: ""' "$FIELD"
grep -Fq 'onTextEdited: root.draftValue = text' "$FIELD"
! grep -Fq 'Binding {' "$FIELD"
! grep -Fq 'onActiveFocusChanged:' "$FIELD"
grep -Fq 'if (next !== root.lastCommittedValue)' "$FIELD"
grep -Fq 'root.settingsObject.save()' "$FIELD"
grep -Fq '.slice(0, 128)' "$FIELD"

# Network routes its font control through the common five-column editor,
# which delegates the font cell to the shared SettingsFontField primitive.
grep -Fq 'SettingsTextStyleEditor {' "$SECTION"
grep -Fq 'fontFamilyProperty: "networkUploadTextFont"' "$SECTION"
grep -Fq 'settingsObject: root.settings' "$SECTION"
! grep -Eq 'FontDialog|networkFontDialog' "$SECTION"

echo 'Shared settings font-field primitive and Network integration: OK'
