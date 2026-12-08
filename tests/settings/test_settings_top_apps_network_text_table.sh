#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplySystemVisual.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
CPU_SECTION="$ROOT/components/settings/sections/SettingsCpuRamSection.qml"
NETWORK_SECTION="$ROOT/components/settings/sections/SettingsNetworkSection.qml"
TOP_APPS="$ROOT/components/TopApps.qml"
NETWORK_PARENT="$ROOT/components/NetworkStat.qml"
NETWORK_ROW="$ROOT/components/NetworkStatRow.qml"

# Six independent Top Apps text roles; every role carries the agreed five fields.
roles=(topAppsCpuTitle topAppsCpuSubtitle topAppsRamTitle topAppsRamSubtitle topAppsProcessName topAppsProcessValue)
for role in "${roles[@]}"; do
    for suffix in Font FontSize Color X Y; do
        key="${role}${suffix}"
        grep -Eq "property (string|int) $key([[:space:]]|:)" "$CONFIG" || { echo "Missing Config property $key" >&2; exit 1; }
        qsw_assert_contains "$DEFAULTS" "${key}:" "default $key"
        qsw_assert_contains "$PERSIST" "${key}: config.${key}" "profile snapshot $key"
        qsw_assert_contains "$RESETS" "\"$key\"" "Reset/profile path $key"
    done
    for prop in "fontFamilyProperty: \"${role}Font\"" "fontSizeProperty: \"${role}FontSize\"" "colorProperty: \"${role}Color\"" "offsetXProperty: \"${role}X\"" "offsetYProperty: \"${role}Y\""; do
        qsw_assert_contains "$CPU_SECTION" "$prop" "$role editor property $prop"
    done
    for suffix in Font FontSize Color X Y; do qsw_assert_contains "$TOP_APPS" "Config.${role}${suffix}" "$role runtime binding $suffix"; done
done
qsw_assert_count "$CPU_SECTION" 'SettingsTextStyleEditor {' 6 'six independent Top Apps style editors'
qsw_assert_count "$CPU_SECTION" 'showColumnHeaders: true' 2 'one shared heading row per text table'
qsw_assert_contains "$CPU_SECTION" 'heading: "Заголовки"' 'header settings group remains'
qsw_assert_contains "$CPU_SECTION" 'heading: "Список приложений"' 'process list style group remains'
qsw_assert_contains "$CPU_SECTION" 'topAppsRowSpacing' 'list spacing remains independent'
qsw_assert_contains "$CPU_SECTION" 'topAppsTopOffset' 'list top position remains independent'
qsw_assert_contains "$TOP_APPS" 'readonly property int effectiveProcessNameFontSize:' 'process name scales independently'
qsw_assert_contains "$TOP_APPS" 'readonly property int effectiveProcessValueFontSize:' 'process value scales independently'
qsw_assert_contains "$TOP_APPS" 'Config.topAppsBarY' 'bar Y is not repurposed as text Y'
qsw_assert_contains "$TOP_APPS" 'clip: false' 'Top Apps text offsets are not clipped by row bounds'

# Network has one complete text style per direction, not split speed/total styles.
for role in networkUploadText networkDownloadText; do
    for suffix in Font FontSize Color X Y; do
        key="${role}${suffix}"
        grep -Eq "property (string|int) $key([[:space:]]|:)" "$CONFIG" || { echo "Missing Config property $key" >&2; exit 1; }
        qsw_assert_contains "$DEFAULTS" "${key}:" "default $key"
        qsw_assert_contains "$PERSIST" "${key}: config.${key}" "profile snapshot $key"
        qsw_assert_contains "$RESETS" "\"$key\"" "Reset/profile path $key"
    done
    for prop in "fontFamilyProperty: \"${role}Font\"" "fontSizeProperty: \"${role}FontSize\"" "colorProperty: \"${role}Color\"" "offsetXProperty: \"${role}X\"" "offsetYProperty: \"${role}Y\""; do
        qsw_assert_contains "$NETWORK_SECTION" "$prop" "$role editor property $prop"
    done
    qsw_assert_contains "$NETWORK_PARENT" "rowFontSize: Config.${role}FontSize" "$role entire-row size binding"
    qsw_assert_contains "$NETWORK_PARENT" "rowTextColor: String(Config.${role}Color" "$role entire-row color binding"
    qsw_assert_contains "$NETWORK_PARENT" "textOffsetX: Config.${role}X" "$role entire-row X binding"
    qsw_assert_contains "$NETWORK_PARENT" "textOffsetY: Config.${role}Y" "$role entire-row Y binding"
done
qsw_assert_count "$NETWORK_SECTION" 'SettingsTextStyleEditor {' 2 'two direction-based Network text editors'
qsw_assert_count "$NETWORK_SECTION" 'showColumnHeaders: true' 1 'Network table labels appear once'
qsw_assert_contains "$NETWORK_ROW" 'Config.uiFontSize(root.rowFontSize)' 'one font size applies to all row text'
qsw_assert_contains "$NETWORK_ROW" 'color: root.rowTextColor' 'one text color applies to all row text'
qsw_assert_contains "$NETWORK_ROW" 'transform: Translate { x: root.effectiveTextX; y: root.effectiveTextY }' 'one X/Y pair applies to the combined speed / total value'
qsw_assert_contains "$NETWORK_ROW" 'Config.resolveFontFamily(root.rowFont)' 'row font resolves through shared helper'
qsw_assert_contains "$NETWORK_PARENT" 'color: String(Config.networkUploadIconColor || "").trim().length > 0 ? Config.networkUploadIconColor : Config.networkUpload' 'Upload icon uses its custom color or direction color fallback'
qsw_assert_contains "$NETWORK_PARENT" 'color: String(Config.networkDownloadIconColor || "").trim().length > 0 ? Config.networkDownloadIconColor : Config.networkDownload' 'Download icon uses its custom color or direction color fallback'

qsw_assert_contains "$NETWORK_PARENT" 'speedText: root.monitor?.data?.net_stat?.speed_up' 'Upload row still shows current speed'
qsw_assert_contains "$NETWORK_PARENT" 'totalText: root.monitor?.data?.net_stat?.up' 'Upload row still shows accumulated total'
qsw_assert_contains "$NETWORK_PARENT" 'speedText: root.monitor?.data?.net_stat?.speed_down' 'Download row still shows current speed'
qsw_assert_contains "$NETWORK_PARENT" 'totalText: root.monitor?.data?.net_stat?.down' 'Download row still shows accumulated total'
qsw_assert_not_contains "$NETWORK_SECTION" 'networkSpeedFont' 'separate speed settings are removed from visible UI'
qsw_assert_not_contains "$NETWORK_SECTION" 'networkTotalFont' 'separate total settings are removed from visible UI'
qsw_assert_not_contains "$PERSIST" 'networkSpeedFont: config.networkSpeedFont' 'new snapshots do not persist split speed settings'
qsw_assert_not_contains "$PERSIST" 'networkTotalFont: config.networkTotalFont' 'new snapshots do not persist split total settings'

# Legacy profile migration is explicit and never overwrites modern role values.
qsw_assert_contains "$SCHEMA" 'legacyTextMappings' 'profile migration table exists'
qsw_assert_contains "$SCHEMA" '{ target: "topAppsProcessName", legacy: "topApps" }' 'Top Apps process style migrates'
qsw_assert_contains "$SCHEMA" 'networkLegacySuffixes' 'legacy split Network styles are collapsed into row styles'
qsw_assert_contains "$SCHEMA" 'var networkRowRoles = ["networkUploadText", "networkDownloadText"]' 'legacy migration populates both direction rows'
qsw_assert_contains "$SCHEMA" 'delete p[obsoleteNetworkTextKeys[onk]]' 'obsolete split fields are removed from normalized profiles'
qsw_assert_contains "$APPLY" 'networkTextRoles = ["networkUploadText", "networkDownloadText"]' 'root settings migration covers both complete rows'
qsw_assert_contains "$APPLY" 'networkSpeedFontSize' 'legacy speed style remains a migration source'
qsw_assert_contains "$SCHEMA" 'delete p.networkFont' 'legacy shared font is folded into direction rows and removed'
qsw_assert_not_contains "$PERSIST" 'networkFont: config.networkFont' 'new profile snapshots do not retain hidden shared Network font'
qsw_assert_contains "$SCOPES" 'prefixes: ["topApps"]' 'Top Apps dirty-scope prefix'
qsw_assert_contains "$SCOPES" 'prefixes: ["network"]' 'Network dirty-scope prefix'

for file in "$CPU_SECTION" "$NETWORK_SECTION" "$TOP_APPS" "$NETWORK_PARENT" "$NETWORK_ROW"; do
    qsw_assert_delimiter_balance "$file" 'Top Apps/Network QML delimiter balance'
done
printf 'Top Apps and Network independent five-field text roles: OK\n'

# A direction renders one semantic text value, not independent speed/total nodes.
qsw_assert_count "$NETWORK_ROW" 'Text {' 1 'Network text row has exactly one combined value Text'
qsw_assert_contains "$NETWORK_ROW" 'text: root.speedText + " / " + root.totalText' 'Network renders speed / total in one text field'
qsw_assert_contains "$NETWORK_ROW" 'elide: Text.ElideMiddle' 'combined value preserves both ends in narrow presentations'
qsw_assert_not_contains "$NETWORK_ROW" 'regularSeparatorText' 'separate regular separator node is removed'
qsw_assert_not_contains "$NETWORK_ROW" 'wideSpeedText' 'separate wide speed node is removed'
qsw_assert_not_contains "$NETWORK_ROW" 'compactSpeedText' 'compact mode no longer suppresses accumulated total'
