#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
STYLE="$ROOT/components/settings/groups/SettingsTextStyleEditor.qml"
FONT="$ROOT/components/settings/primitives/SettingsFontField.qml"

[[ -f "$STYLE" ]] || { echo 'SettingsTextStyleEditor editor is missing' >&2; exit 1; }
for fragment in \
    'property var targetObject: null' \
    'property var settingsObject: null' \
    'property string sectionLabel: ""' \
    'property bool showColumnHeaders: false' \
    'property string fontFamilyProperty: ""' \
    'property bool useExplicitFontFamilyValue: false' \
    'property string explicitFontFamilyValue: ""' \
    'property string fontSizeProperty: ""' \
    'property string colorProperty: ""' \
    'property string offsetXProperty: ""' \
    'property string offsetYProperty: ""'; do
    qsw_assert_contains "$STYLE" "$fragment" "SettingsTextStyleEditor property: $fragment"
done
for fragment in \
    'SettingsFontField {' \
    'SettingsNumberField {' \
    'SettingsColorField {' \
    'showResetButton: false' \
    'targetProperty: root.fontFamilyProperty' \
    'root.useExplicitFontFamilyValue' \
    'root.explicitFontFamilyValue' \
    'targetProperty: root.fontSizeProperty' \
    'targetProperty: root.colorProperty' \
    'targetProperty: root.offsetXProperty' \
    'targetProperty: root.offsetYProperty' \
    'root.settingsObject' \
    'root.saveOnEdit' \
    'root.searchId("offset-x")' \
    'root.searchId("offset-y")' \
    'function currentValue(propertyName, fallback)' \
    'Math.floor((root.width - root.fixedColumnsWidth) / 2)' \
    'property color colorFallback: Config.text' \
    'property string offsetYLabel: "Y"'; do
    qsw_assert_contains "$STYLE" "$fragment" "SettingsTextStyleEditor: $fragment"
done
qsw_assert_not_contains "$STYLE" 'SettingsResetButton {' 'text rows do not expose a local Reset button'
qsw_assert_not_contains "$STYLE" 'resetAvailable' 'text rows do not calculate local Reset availability'
qsw_assert_not_contains "$STYLE" 'function resetStyle()' 'text rows do not implement their own Reset path'
qsw_assert_not_contains "$STYLE" 'TextStyleDefaults' 'text rows do not resolve Reset defaults'
qsw_assert_not_contains "$STYLE" 'localValueRevision' 'text rows do not use a local Reset revision'
qsw_assert_contains "$STYLE" 'root.settingsObject.textStyleResetRevision' 'shared editor observes global Reset/profile invalidation'
qsw_assert_contains "$STYLE" 'root.settingsObject.profilesRevision' 'shared editor observes saved profile changes'
qsw_assert_contains "$STYLE" 'var revision = root.externalValueRevision' 'dynamic property reads are invalidated on external Reset/profile changes'
qsw_assert_count "$STYLE" 'externalValueRevision: root.externalValueRevision' 7 'five core fields plus shared outline color and width synchronize after external Reset/profile changes'
qsw_assert_contains "$FONT" 'property bool showResetButton: true' 'standalone font fields retain their system-font reset'
qsw_assert_contains "$FONT" 'visible: root.showResetButton' 'font reset remains optional outside the common text table'
qsw_assert_contains "$STYLE" 'Math.floor((root.width - root.fixedColumnsWidth) / 2)' 'font field uses the flexible table column'
qsw_assert_contains "$STYLE" 'color: Config.textMuted' 'column headers use existing muted text color'
qsw_assert_contains "$STYLE" 'font.pixelSize: Config.settingsUiSize(10)' 'column headers use established settings-label size'
qsw_assert_contains "$STYLE" 'verticalAlignment: Text.AlignVCenter' 'column labels align vertically'
qsw_assert_contains "$STYLE" 'property int columnSpacing: 8' 'column spacing matches existing settings tables'
qsw_assert_count "$STYLE" 'SettingsFontField {' 1 'one font field is present in each text row'
qsw_assert_count "$STYLE" 'SettingsNumberField {' 4 'size X/Y and optional outline width use common numeric fields'
qsw_assert_count "$STYLE" 'SettingsColorField {' 2 'text color and optional outline color use common color fields'
qsw_assert_delimiter_balance "$STYLE" 'text style editor delimiter balance'

echo 'SettingsTextStyleEditor five-field row without primitive Reset: PASS'
