#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
SECTION="$ROOT/components/settings/sections/SettingsOsdSection.qml"
OSD="$ROOT/components/osd/SystemOsd.qml"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyBehaviour.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SUBTABS="$ROOT/js/settings/SettingsSubTabScopes.js"
CHECK="$ROOT/CHECK.sh"

for file in "$CONFIG" "$DEFAULTS" "$SECTION" "$OSD" "$PERSIST" "$APPLY" "$RESETS" "$SUBTABS"; do
    [[ -s "$file" ]] || { printf 'Player OSD fallback icon style: missing %s\n' "$file" >&2; exit 1; }
done

# Full shared six-parameter contract is visible and attached to the Player OSD subtab.
for token in \
    'iconProperty: "playerOsdFallbackIcon"' \
    'sizeProperty: "playerOsdFallbackIconSize"' \
    'colorProperty: "playerOsdFallbackIconColor"' \
    'offsetXProperty: "playerOsdFallbackIconX"' \
    'offsetYProperty: "playerOsdFallbackIconY"' \
    'enabledProperty: "playerOsdFallbackIconEnabled"' \
    'searchPrefix: "player-osd-fallback-icon"' \
    'colorFallback: Config.playerOsdIntegrateWithNotifications ? Config.text : Config.textMuted' \
    'settingsObject: root.settings'; do
    qsw_assert_contains "$SECTION" "$token" "Player OSD fallback icon editor exposes $token"
done
qsw_assert_contains "$SECTION" 'import "../groups"' 'OSD settings imports the shared icon editor'
qsw_assert_contains "$SECTION" 'Настройки Glyph применяются только когда обложка отсутствует.' 'UI explains fallback-only behavior'

# Defaults preserve the existing 28px standalone glyph and 23px integrated glyph.
for token in \
    'property string playerOsdFallbackIcon: SettingsDefaults.value("playerOsdFallbackIcon")' \
    'property int playerOsdFallbackIconSize: SettingsDefaults.value("playerOsdFallbackIconSize")' \
    'property string playerOsdFallbackIconColor: SettingsDefaults.value("playerOsdFallbackIconColor")' \
    'property int playerOsdFallbackIconX: SettingsDefaults.value("playerOsdFallbackIconX")' \
    'property int playerOsdFallbackIconY: SettingsDefaults.value("playerOsdFallbackIconY")' \
    'property bool playerOsdFallbackIconEnabled: SettingsDefaults.value("playerOsdFallbackIconEnabled")'; do
    qsw_assert_contains "$CONFIG" "$token" "Config default $token"
done
qsw_assert_contains "$OSD" 'Config.playerOsdIntegrateWithNotifications ? 23 / 28 : 1' 'single size setting preserves both old Player OSD presentations'
qsw_assert_contains "$OSD" 'Config.playerOsdIntegrateWithNotifications ? Config.text : Config.textMuted' 'blank color preserves Player-specific legacy colors'

# Both standard and integrated media fallback render paths use the same style keys.
qsw_assert_count "$OSD" 'text: Config.playerOsdFallbackIcon' 1 'standalone media fallback uses configured Glyph'
qsw_assert_contains "$OSD" 'root.presentationMode === "media" ? Config.playerOsdFallbackIcon : "DND"' 'integrated media fallback uses configured Glyph'
qsw_assert_contains "$OSD" 'opacity: Config.playerOsdFallbackIconEnabled ? 1 : 0' 'standalone visibility only hides fallback Glyph'
qsw_assert_contains "$OSD" 'root.presentationMode === "media" && !Config.playerOsdFallbackIconEnabled' 'integrated visibility only hides fallback Glyph'
qsw_assert_contains "$OSD" 'visible: mediaCover.status !== Image.Ready' 'artwork remains preferred over fallback Glyph'
qsw_assert_contains "$OSD" 'visible: root.presentationMode !== "media" || integratedMediaCover.status !== Image.Ready' 'integrated artwork remains preferred over fallback Glyph'

# Persistence, apply validation, Reset, and page scoping all include the complete key set.
for key in playerOsdFallbackIcon playerOsdFallbackIconSize playerOsdFallbackIconColor playerOsdFallbackIconX playerOsdFallbackIconY playerOsdFallbackIconEnabled; do
    qsw_assert_contains "$PERSIST" "$key:" "$key is stored in the profile snapshot"
    qsw_assert_contains "$RESETS" "\"$key\"" "$key is restored by OSD Reset"
    qsw_assert_contains "$SUBTABS" "$key" "$key belongs to the Player OSD subtab"
done
for token in \
    'if (o.playerOsdFallbackIcon !== undefined)' \
    'Math.max(6, Math.min(64, Math.round(playerOsdFallbackIconSize)))' \
    'Math.max(-100, Math.min(100, Math.round(playerOsdFallbackIconX)))' \
    'Math.max(-100, Math.min(100, Math.round(playerOsdFallbackIconY)))' \
    'Schema.normalizeSavedColor(o.playerOsdFallbackIconColor, "")' \
    'Config.playerOsdFallbackIconEnabled = o.playerOsdFallbackIconEnabled === true'; do
    qsw_assert_contains "$APPLY" "$token" "profile apply validates $token"
done
qsw_assert_contains "$RESETS" 'var defaults = owner && owner.defaultConfig ? owner.defaultConfig : ({})' 'OSD reset reads the canonical defaults table'
qsw_assert_contains "$RESETS" 'if (!profile || profile[key] === undefined)' 'legacy profiles receive missing OSD values from canonical defaults'
qsw_assert_contains "$DEFAULTS" 'playerOsdFallbackIcon: "\uF001"' 'canonical glyph default preserves the fallback icon'
qsw_assert_contains "$DEFAULTS" 'playerOsdFallbackIconSize: 28' 'canonical size default preserves the standalone fallback scale'  
qsw_assert_contains "$CHECK" 'test_player_osd_fallback_icon_style.sh' 'test is registered in CHECK'

qsw_assert_delimiter_balance "$SECTION" 'Player OSD settings QML delimiters'
qsw_assert_delimiter_balance "$OSD" 'System OSD QML delimiters'
printf 'Player OSD fallback icon shared six-parameter style, rendering, persistence, Reset and profile compatibility: PASS\n'
