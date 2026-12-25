#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
EDITOR="$ROOT/components/settings/groups/SettingsIconStyleEditor.qml"

[[ -f "$EDITOR" ]] || { echo 'SettingsIconStyleEditor is missing' >&2; exit 1; }
for fragment in \
    'property var targetObject: Config' \
    'property var settingsObject: Settings' \
    'property string sectionLabel: ""' \
    'property string iconProperty: ""' \
    'property var iconVariantValueReader: null' \
    'property var iconVariantValueWriter: null' \
    'property var fontVariantValueReader: null' \
    'property var fontVariantValueWriter: null' \
    'iconValueReader: root.iconVariantValueReader' \
    'fontValueWriter: root.fontVariantValueWriter' \
    'property string sizeProperty: ""' \
    'property string colorProperty: ""' \
    'property string offsetXProperty: ""' \
    'property string offsetYProperty: ""' \
    'property string enabledProperty: ""' \
    'property bool reserveEnabledColumn: false' \
    'property int colorWidth: 104' \
    'property int colorFieldWidth: 58' \
    'function currentValue(propertyName, fallback)' \
    'function writeValue(propertyName, value)' \
    'readonly property bool canResetStyle:' \
    'function resetIconStyle()' \
    'SettingsResetButton {' \
    'property bool showResetButton: false' \
    'function normalizedIcon(value)' \
    'root.settingsObject.textStyleResetRevision' \
    'root.settingsObject.profilesRevision' \
    'SettingsTextField {' \
    'SettingsNumberField {' \
    'SettingsColorField {' \
    'SettingsCheckBox {' \
    'externalValueRevision: root.externalValueRevision' \
    'root.settingsObject.save()' \
    'root.searchId("glyph")'; do
    qsw_assert_contains "$EDITOR" "$fragment" "shared icon editor: $fragment"
done
qsw_assert_contains "$EDITOR" '.replace(/[' 'icon glyph input removes control characters before Config write'
qsw_assert_delimiter_balance "$EDITOR" 'shared icon editor delimiter balance'

echo 'SettingsIconStyleEditor shared glyph/size/color/offset/visibility editor: PASS'
