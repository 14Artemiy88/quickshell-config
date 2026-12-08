#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SECTION="$ROOT/components/settings/sections/SettingsVolumeSection.qml"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplySystemVisual.js"
OSD="$ROOT/components/osd/SystemOsd.qml"

# The shared icon editor owns two independent, complete Volume icon styles.
qsw_assert_contains "$SECTION" 'changeKeys: ({ keys: [' 'Volume icon group includes all icon-style keys in its Reset scope'
qsw_assert_count "$SECTION" 'SettingsIconStyleEditor {' 2 'normal and muted icons both use the shared editor'
for role in volumeIcon volumeMutedIcon; do
    for suffix in '' Size Color X Y Enabled; do
        key="${role}${suffix}"
        qsw_assert_contains "$SECTION" "\"$key\"" "Volume icon Reset scope contains $key"
        qsw_assert_contains "$CONFIG" "$key:" "Config declares $key"
        qsw_assert_contains "$DEFAULTS" "$key:" "default profile declares $key"
        qsw_assert_contains "$PERSIST" "$key: config.$key" "settings snapshot persists $key"
    done
done
qsw_assert_contains "$SECTION" 'iconProperty: "volumeIcon"' 'normal volume icon keeps its Config key'
qsw_assert_contains "$SECTION" 'sizeProperty: "volumeIconSize"' 'normal volume icon has independent size'
qsw_assert_contains "$SECTION" 'colorProperty: "volumeIconColor"' 'normal volume icon has independent color'
qsw_assert_contains "$SECTION" 'offsetXProperty: "volumeIconX"' 'normal volume icon has independent X offset'
qsw_assert_contains "$SECTION" 'offsetYProperty: "volumeIconY"' 'normal volume icon has independent Y offset'
qsw_assert_contains "$SECTION" 'enabledProperty: "volumeIconEnabled"' 'normal volume icon has independent visibility'
qsw_assert_contains "$SECTION" 'Text { width: 140; text: "Цвет"' 'Volume icon editor header aligns with the shared color column'
qsw_assert_contains "$SECTION" 'columnSpacing: 3' 'Volume icon rows compact their column spacing to fit the settings page'
for width in 'labelWidth: 64' 'iconWidth: 40' 'sizeWidth: 38' 'offsetWidth: 29' 'enabledWidth: 24'; do
    qsw_assert_contains "$SECTION" "$width" "Volume icon editor uses responsive column width $width"
done
qsw_assert_not_contains "$SECTION" 'colorWidth:' 'Volume does not override the shared color-column width'
qsw_assert_contains "$ROOT/components/settings/groups/SettingsIconStyleEditor.qml" 'property int colorWidth: 104' 'Volume inherits the restored shared color column'
qsw_assert_contains "$SECTION" 'iconProperty: "volumeMutedIcon"' 'muted icon keeps its Config key'
qsw_assert_contains "$SECTION" 'sizeProperty: "volumeMutedIconSize"' 'muted icon has independent size'
qsw_assert_contains "$SECTION" 'colorProperty: "volumeMutedIconColor"' 'muted icon has independent color'
qsw_assert_contains "$SECTION" 'offsetXProperty: "volumeMutedIconX"' 'muted icon has independent X offset'
qsw_assert_contains "$SECTION" 'offsetYProperty: "volumeMutedIconY"' 'muted icon has independent Y offset'
qsw_assert_contains "$SECTION" 'enabledProperty: "volumeMutedIconEnabled"' 'muted icon has independent visibility'
qsw_assert_contains "$SECTION" 'iconFallback: "󰕾"' 'normal icon retains the existing default glyph'
qsw_assert_contains "$SECTION" 'iconFallback: "󰖁"' 'muted icon retains the existing default glyph'
qsw_assert_contains "$SECTION" 'sectionLabel: "Громкость"' 'normal icon retains its label'
qsw_assert_contains "$SECTION" 'sectionLabel: "Без звука"' 'muted icon retains its label'
qsw_assert_contains "$SECTION" 'searchPrefix: "volume-main-icon"' 'normal icon has a stable search path'
qsw_assert_contains "$SECTION" 'searchPrefix: "volume-muted-icon"' 'muted icon has a stable search path'
qsw_assert_not_contains "$SECTION" 'SettingsTextField {' 'duplicate local glyph controls are removed'
qsw_assert_contains "$ROOT/components/settings/groups/SettingsIconStyleEditor.qml" 'root.currentValue(root.colorProperty, root.colorFallback) || root.colorFallback' 'an empty color override is displayed as the current theme text color'
qsw_assert_contains "$CONFIG" 'property string volumeIcon: SettingsDefaults.value("volumeIcon")' 'normal glyph default stays unchanged'
qsw_assert_contains "$CONFIG" 'property string volumeMutedIcon: SettingsDefaults.value("volumeMutedIcon")' 'muted glyph default stays unchanged'
qsw_assert_contains "$CONFIG" 'property int volumeIconSize: SettingsDefaults.value("volumeIconSize")' 'normal icon size preserves the old 16px module appearance'
qsw_assert_contains "$CONFIG" 'property int volumeMutedIconSize: SettingsDefaults.value("volumeMutedIconSize")' 'muted icon size preserves the old 16px module appearance'
qsw_assert_contains "$DEFAULTS" 'volumeIcon: "󰕾"' 'normal profile glyph default stays unchanged'
qsw_assert_contains "$DEFAULTS" 'volumeMutedIcon: "󰖁"' 'muted profile glyph default stays unchanged'

# Both rendering surfaces consume the same independent icon settings. The OSD
# keeps its original 23px relative scale while the module remains 16px by default.
qsw_assert_contains "$ROOT/components/Volumes.qml" 'Config.uiFontSize(root.mainIconSize) * root.presentationScale' 'Volume module uses configured icon size'
qsw_assert_contains "$ROOT/components/Volumes.qml" 'color: root.mainIconColor' 'Volume module uses configured icon color'
qsw_assert_contains "$ROOT/components/Volumes.qml" 'transform: Translate { x: root.mainIconX; y: root.mainIconY }' 'Volume module uses independent icon offsets'
qsw_assert_contains "$ROOT/components/Volumes.qml" 'visible: root.mainIconEnabled' 'Volume module honors icon visibility'
qsw_assert_contains "$OSD" 'root.volumeOsdIconPixelSize' 'both OSD presentations use configured size'
qsw_assert_contains "$OSD" 'readonly property real volumeOsdIconScale: 23 / 16' 'OSD retains its original larger relative icon size'
qsw_assert_contains "$OSD" 'color: root.volumeIconColor' 'OSD uses configured icon color'
qsw_assert_contains "$OSD" 'x: root.volumeIconX' 'OSD uses configured X offset'
qsw_assert_contains "$OSD" 'y: root.volumeIconY' 'OSD uses configured Y offset'
qsw_assert_contains "$OSD" 'opacity: root.volumeIconEnabled ? 1 : 0' 'standalone OSD honors icon visibility without changing layout'

# Profile application, reset, and the visual snapshot loader cover the added keys.
for key in volumeIconSize volumeIconX volumeIconY volumeMutedIconSize volumeMutedIconX volumeMutedIconY; do
    qsw_assert_contains "$APPLY" "[\"$key\"" "settings apply clamps $key"
done
for key in volumeIconColor volumeMutedIconColor; do
    qsw_assert_contains "$APPLY" "o.$key !== undefined" "settings apply validates $key"
done
for key in volumeIconEnabled volumeMutedIconEnabled; do
    qsw_assert_contains "$APPLY" "o.$key !== undefined" "settings apply restores $key"
done
for key in volumeIcon volumeIconSize volumeIconColor volumeIconX volumeIconY volumeIconEnabled volumeMutedIcon volumeMutedIconSize volumeMutedIconColor volumeMutedIconX volumeMutedIconY volumeMutedIconEnabled; do
    qsw_assert_contains "$ROOT/js/settings/SettingsResets.js" "\"$key\"" "Volume Reset restores $key"
    qsw_assert_contains "$ROOT/js/settings/SettingsSubTabScopes.js" "\"$key\"" "Volume icon save scope tracks $key"
done
qsw_assert_delimiter_balance "$SECTION" 'Volume settings section delimiter balance'

echo 'Volume icons use shared SettingsIconStyleEditor: PASS'
