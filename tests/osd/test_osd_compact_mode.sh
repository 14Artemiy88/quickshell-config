#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

OSD="$ROOT/components/osd/SystemOsd.qml"
SECTION="$ROOT/components/settings/sections/SettingsOsdSection.qml"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyBehaviour.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
REGISTRY="$ROOT/js/settings/SettingsScopeRegistry.js"
SUBTABS="$ROOT/js/settings/SettingsSubTabScopes.js"
CHECK="$ROOT/CHECK.sh"

for file in "$OSD" "$SECTION" "$CONFIG" "$DEFAULTS" "$PERSIST" "$APPLY" "$SCHEMA" "$RESETS" "$REGISTRY" "$SUBTABS"; do
    [[ -s "$file" ]] || { printf 'Compact OSD: missing %s\n' "$file" >&2; exit 1; }
done

for key in volumeOsdCompactMode playerOsdCompactMode notificationsDndOsdCompactMode; do
    qsw_assert_contains "$CONFIG" "property bool $key: SettingsDefaults.value(\"$key\")" "$key is declared independently through canonical defaults"
    qsw_assert_contains "$DEFAULTS" "$key: false" "$key has an independent profile default"
    qsw_assert_contains "$PERSIST" "$key: config.$key === true" "$key is serialized independently"
    qsw_assert_contains "$RESETS" "$key" "$key belongs to OSD reset"
    qsw_assert_contains "$SUBTABS" "$key" "$key is scoped to its own OSD subtab"
    needle="changeKeys: ({ keys: [\"$key\"] })"
    qsw_assert_contains "$SECTION" "$needle" "$key has an independent Save/Reset scope"
done

qsw_assert_contains "$SCHEMA" 'delete p.osdCompactMode' 'legacy shared compact setting is discarded'
qsw_assert_not_contains "$SCHEMA" 'p[compactModeKey] = legacyCompactMode' 'legacy shared compact setting is not copied to all presentations'
qsw_assert_contains "$APPLY" 'if (o[compactKey] !== undefined)' 'profile apply updates only an explicitly supplied presentation setting'
qsw_assert_not_contains "$APPLY" 'var legacyCompactMode = o.osdCompactMode' 'profile apply does not reactivate the old global switch'
qsw_assert_contains "$REGISTRY" 'startsWithAny(root, ["volumeOsd", "animationVolumeOsd", "playerOsd"' 'OSD scope owns all per-presentation compact keys'
qsw_assert_contains "$OSD" 'root.presentationMode === "media" ? Config.playerOsdCompactMode' 'runtime directly binds the Player compact switch'
qsw_assert_contains "$OSD" 'root.presentationMode === "dnd" ? Config.notificationsDndOsdCompactMode' 'runtime directly binds the DND compact switch'
qsw_assert_contains "$OSD" 'Config.volumeOsdCompactMode' 'runtime directly binds the Volume compact switch'
qsw_assert_not_contains "$OSD" 'Config[root.compactModeKey]' 'runtime avoids dynamic Config indexing for reactive compact state' 
qsw_assert_contains "$SECTION" 'heading: "Компактное отображение громкости"' 'Volume has a dedicated compact setting'
qsw_assert_contains "$SECTION" 'heading: "Компактное отображение плеера"' 'Player has a dedicated compact setting'
qsw_assert_contains "$SECTION" 'heading: "Компактное отображение режима Не беспокоить"' 'DND has a dedicated compact setting'
qsw_assert_contains "$CHECK" 'test_osd_compact_mode.sh' 'compact OSD test is registered in CHECK'

qsw_assert_delimiter_balance "$OSD" 'System OSD QML delimiters'
qsw_assert_delimiter_balance "$SECTION" 'OSD settings QML delimiters'
printf 'OSD compact layout: independent Volume/Player/DND settings, migration, persistence, Reset and runtime: PASS\n'
