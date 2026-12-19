#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
CONFIG="$ROOT/Config.qml"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplySystemVisual.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
SECTION="$ROOT/components/settings/sections/SettingsLauncherSection.qml"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
SUITE="$ROOT/tests/qml/launcher/wallpaper_preferences.qml"

qsw_assert_contains "$DEFAULTS" 'launcherWallpaperDirectoryOverrides: ({})' 'override map has an independent empty default'
qsw_assert_contains "$CONFIG" 'property var launcherWallpaperDirectoryOverrides: SettingsDefaults.value("launcherWallpaperDirectoryOverrides")' 'Config exposes the profile map'
qsw_assert_contains "$PERSIST" 'launcherWallpaperDirectoryOverrides: clonePlainObjectOrEmpty(config.launcherWallpaperDirectoryOverrides)' 'profile snapshot deep-clones a valid map and rejects malformed Config values'
qsw_assert_contains "$PERSIST" 'var SETTINGS_SCHEMA_VERSION = 7' 'optional override map preserves the existing settings schema version'
qsw_assert_contains "$APPLY" 'function cloneLauncherWallpaperDirectoryOverrides(value)' 'profile apply has a defensive plain-object clone helper'
qsw_assert_contains "$APPLY" 'Config.launcherWallpaperDirectoryOverrides = cloneLauncherWallpaperDirectoryOverrides(o.launcherWallpaperDirectoryOverrides)' 'profile apply immutably replaces the override map'
qsw_assert_contains "$APPLY" 'Config.launcherWallpaperDirectory = String(o.launcherWallpaperDirectory || "")' 'global wallpaper directory restore remains unchanged'
qsw_assert_contains "$RESETS" '"launcherWallpaperDirectory", "launcherWallpaperDirectoryOverrides", "launcherCrossSearchProjects"' 'Launcher page Reset includes the override map'
qsw_assert_contains "$RESETS" '"launcherDynamicSchemeVariant", "launcherWallpaperDirectory", "launcherWallpaperDirectoryOverrides", "launcherTabLabels"' 'legacy Launcher profiles inherit the empty override map'
qsw_assert_contains "$RESETS" 'config[name] = cloneLauncherWallpaperDirectoryOverrides(profileOverrides)' 'Reset clones valid profile maps and normalizes malformed/missing maps'
qsw_assert_contains "$SCOPES" '{ keys: ["launcherFuzzySearchWallpapers", "launcherWallpaperDirectory", "launcherWallpaperDirectoryOverrides"] }' 'Launcher Search Wallpapers subtab owns the override map'
qsw_assert_contains "$SECTION" 'changeKeys: ({ keys: ["launcherWallpaperDirectory", "launcherWallpaperDirectoryOverrides"] })' 'wallpaper SettingsGroup dirty/save scope includes the map'
qsw_assert_contains "$SECTION" 'launcherWallpaperDirectoryField' 'existing global directory editor remains in place'
qsw_assert_contains "$LAUNCHER" 'return LauncherWallpaperPicker.effectiveWallpaperDirectory(' 'live catalogue uses the shared per-output directory resolver'
qsw_assert_contains "$LAUNCHER" 'Config.launcherWallpaperDirectoryOverrides,' 'live catalogue reads the saved per-output override map'
qsw_assert_contains "$LAUNCHER" 'Config.launcherWallpaperDirectory,' 'global directory remains the effective-path fallback'
qsw_assert_contains "$LAUNCHER" 'Quickshell.screens,' 'override resolution uses the live output connector inventory'
qsw_assert_contains "$PERSIST" 'var SETTINGS_SCHEMA_VERSION = 7' 'additive optional map does not bump the settings schema'
qsw_assert_contains "$SUITE" 'Persistence.diffValue(' 'QML coverage exercises sparse profile map replacement'
qsw_assert_contains "$SUITE" 'Persistence.mergeProfileDelta(' 'QML coverage proves deleted keys stay deleted after profile expansion'
qsw_assert_contains "$SUITE" 'Resets.resetLauncherSettings(owner, resetConfig)' 'QML coverage exercises Launcher page Reset'
qsw_assert_contains "$SUITE" 'legacy profiles missing the new map reset it to the empty default' 'QML coverage protects legacy profile fallback'
qsw_assert_delimiter_balance "$SUITE" 'Launcher wallpaper directory override QML suite delimiters'

printf 'Launcher wallpaper directory override profile/config/save/reset plumbing: OK\n'
