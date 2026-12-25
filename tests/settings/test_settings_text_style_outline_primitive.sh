#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
EDITOR="$ROOT/components/settings/groups/SettingsTextStyleEditor.qml"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSISTENCE="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyCore.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPE="$ROOT/js/settings/SettingsScopeRegistry.js"
for token in \
    'readonly property string outlineStyleId: root.fontFamilyProperty.trim()' \
    'readonly property bool hasOutlineSettings: root.showOutlineSettings
        && root.outlineStyleId.length > 0 && root.hasAnyBaseTextProperty' \
    'property string outlineEnabledLabel: "Обводка"' \
    'checked: root.currentOutlineValue("enabled") === true' \
    'onToggled: root.setOutlineValue("enabled", checked)' \
    'function currentOutlineValue(field)' \
    'function setOutlineValue(field, value)' \
    'Config.textStyleOutlineSettings = next' \
    'label: root.outlineColorLabel' \
    'label: root.outlineWidthLabel' \
    'valueWriter: function(value) { root.setOutlineValue("width", value) }' \
    'animationDuration: Config.animationDuration(180, "appearance")'; do
    qsw_assert_contains "$EDITOR" "$token" "shared text-style outline primitive: $token"
done
for pair in \
    "$CONFIG|property var textStyleOutlineSettings: SettingsDefaults.value(\"textStyleOutlineSettings\")|Config per-role outline map" \
    "$DEFAULTS|textStyleOutlineSettings: ({})|default outline map" \
    "$PERSISTENCE|textStyleOutlineSettings: cloneValue(config.textStyleOutlineSettings|profile snapshot persists outlines" \
    "$APPLY|Schema.normalizeTextStyleOutlineSettings|load normalizes shared outline map" \
    "$SCHEMA|function normalizeTextStyleOutlineSettings(source, isSparse)|profile outline map normalization" \
    "$SCHEMA|migrateLegacyPlayerTextOutlineSettings|legacy Player outline migration" \
    "$RESETS|applyScopedTextStyleOutlineMap|module Reset restores only matching role entries" \
    "$SCOPE|textStyleRoleMatchesScope|scoped profile Save/Reset ownership"; do
    IFS='|' read -r file token label <<< "$pair"
    qsw_assert_contains "$file" "$token" "$label"
done
qsw_assert_not_contains "$ROOT/components/settings/sections/SettingsPlayerSection.qml" 'outlineColorProperty:' 'no per-consumer outline wiring remains'
qsw_assert_not_contains "$ROOT/components/settings/sections/SettingsPlayerSection.qml" 'outlineWidthProperty:' 'no per-consumer outline width wiring remains'
qsw_assert_delimiter_balance "$EDITOR" 'text style editor outline delimiter balance'
qsw_assert_before "$EDITOR" 'checked: root.currentOutlineValue("enabled") === true' 'label: root.outlineColorLabel' 'outline toggle precedes adjacent detail controls'
qsw_assert_contains "$EDITOR" 'height: root.hasOutlineSettings ? 30 : 0' 'outline toggle occupies a row below the main text controls'
qsw_assert_contains "$EDITOR" 'property int outlineWidthMaximum: 4' 'outline width has a bounded shared range'
echo 'Settings text-style outline shared primitive: PASS'
