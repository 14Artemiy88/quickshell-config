#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
WINDOW="$ROOT/components/PowerWindow.qml"
SECTION="$ROOT/components/settings/sections/SettingsPowerWindowSection.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
PERSISTENCE="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyBehaviour.js"
APPLY_CORE="$ROOT/js/settings/SettingsApplyCore.js"
SETTINGS_APPLY="$ROOT/js/settings/SettingsApply.js"
PROFILES="$ROOT/js/settings/SettingsProfiles.js"
RESET="$ROOT/js/settings/SettingsResets.js"
SCOPE="$ROOT/js/settings/SettingsScopeRegistry.js"
CONFIG="$ROOT/Config.qml"

for file in "$WINDOW" "$SECTION" "$DEFAULTS" "$SCHEMA" "$PERSISTENCE" "$APPLY" "$APPLY_CORE" "$SETTINGS_APPLY" "$PROFILES" "$RESET" "$SCOPE" "$CONFIG"; do
  [[ -s "$file" ]] || fail "Required Power Window animation file is missing: ${file#$ROOT/}"
done

qsw_assert_contains "$WINDOW" 'Config.animationPowerWindowVisibilityStyle' 'Power Window runtime uses its independent transition style'
qsw_assert_contains "$WINDOW" 'Config.animationPowerWindowVisibilityProfile' 'Power Window runtime uses its independent easing profile'
qsw_assert_contains "$WINDOW" 'Config.animationPowerWindowVisibilityDuration' 'Power Window runtime uses its independent duration'
qsw_assert_not_contains "$WINDOW" 'Config.animationDashboardVisibility' 'Power Window animation no longer follows Dashboard settings'
qsw_assert_contains "$WINDOW" 'DashboardAnimation.geometryReady(' 'Panel entrance waits for validated compositor geometry'
qsw_assert_contains "$WINDOW" 'root.keepPanelDuringClose = true' 'Panel remains rendered while its exit transition runs'
qsw_assert_contains "$WINDOW" 'root.visibilityAnimationDuration + 24' 'Panel lifetime covers its configured close animation'

qsw_assert_contains "$SECTION" 'heading: "Появление и исчезновение окна"' 'Power Window has settings for the whole window, not its buttons'
qsw_assert_contains "$SECTION" 'animationPowerWindowVisibilityStyle' 'Direction selector writes the dedicated Power Window style'
qsw_assert_contains "$SECTION" 'animationPowerWindowVisibilityProfile' 'Easing control writes the dedicated Power Window profile'
qsw_assert_contains "$SECTION" 'animationPowerWindowVisibilityDuration' 'Duration control writes the dedicated Power Window duration'
qsw_assert_contains "$SECTION" 'Эти параметры независимы от анимации Dashboard и Launcher.' 'Settings communicate that this animation is independent'
qsw_assert_contains "$DEFAULTS" 'animationPowerWindowVisibilityStyle: "auto"' 'Default style preserves previous Dashboard-driven behavior'
qsw_assert_contains "$DEFAULTS" 'animationPowerWindowVisibilityProfile: "ease-out"' 'Default easing is centralized'
qsw_assert_contains "$DEFAULTS" 'animationPowerWindowVisibilityDuration: 300' 'Default duration is centralized'
qsw_assert_contains "$CONFIG" 'property string animationPowerWindowVisibilityStyle: SettingsDefaults.value("animationPowerWindowVisibilityStyle")' 'Config exposes the canonical style property'
qsw_assert_contains "$PERSISTENCE" 'animationPowerWindowVisibilityStyle: config.animationPowerWindowVisibilityStyle' 'Style is persisted into profiles'
qsw_assert_contains "$APPLY" 'Config.animationPowerWindowVisibilityStyle = powerWindowVisibilityStyle' 'Profile loading restores the direction'
qsw_assert_contains "$APPLY" '"animationPowerWindowVisibilityProfile"' 'Profile loading restores the easing curve'
qsw_assert_contains "$APPLY_CORE" 'Config.animationPowerWindowVisibilityDuration = Math.max(0, Math.min(5000, Math.round(powerWindowDuration)))' 'Profile loading clamps the duration'
qsw_assert_contains "$SCHEMA" 'normalizePowerWindowVisibilitySettings(p, !!isSparse)' 'Power Window profile values are validated and clamped'
qsw_assert_contains "$PERSISTENCE" 'var SETTINGS_SCHEMA_VERSION = 7' 'Power Window independence remains covered by the current settings schema'
qsw_assert_contains "$ROOT/js/settings/SettingsProfiles.js" 'Number(stored.settingsSchemaVersion || 0) < 5' 'Old documents migrate the former Dashboard-driven Power Window transition once'
qsw_assert_contains "$SETTINGS_APPLY" 'Profiles.migratePowerWindowVisibilityFromDashboard(o)' 'Legacy full snapshots migrate before applying runtime values'
qsw_assert_contains "$SETTINGS_APPLY" '.import "SettingsProfiles.js" as Profiles' 'Settings application uses the versioned migration helper'
qsw_assert_not_contains "$SCHEMA" 'animationPowerWindowVisibilityStyle", "animationDashboardVisibilityStyle' 'Generic normalization does not couple current sparse profiles'
qsw_assert_contains "$RESET" 'config.animationPowerWindowVisibilityStyle' 'Power Window page Reset restores its own style'
qsw_assert_contains "$RESET" 'config.animationPowerWindowVisibilityDuration' 'Power Window page Reset restores its own duration'
qsw_assert_contains "$SCOPE" 'startsWithAny(root, ["powerWindow", "animationPowerWindowVisibility"])' 'Power Window Save/Reset scope owns the three animation settings'
qsw_assert_not_contains "$DEFAULTS" 'powerWindowButtonAnimationStyle' 'Mistaken per-button animation defaults are removed'
qsw_assert_not_contains "$SECTION" 'Анимация появления кнопок' 'Power Window page does not expose the mistaken button animation controls'

for file in "$WINDOW" "$SECTION" "$APPLY" "$APPLY_CORE" "$SETTINGS_APPLY" "$RESET"; do
  qsw_assert_delimiter_balance "$file" "Power Window window-animation delimiter balance: ${file#$ROOT/}"
done
printf 'Power Window whole-window entrance/exit animation, profile lifecycle and independent settings: PASS\n'
