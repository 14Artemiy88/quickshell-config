#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
OSD="$ROOT/components/osd/SystemOsd.qml"
SECTION="$ROOT/components/settings/sections/SettingsOsdSection.qml"
GROUP="$ROOT/components/settings/sections/SettingsOsdTimeoutIndicatorGroup.qml"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
APPLY="$ROOT/js/settings/SettingsApplyBehaviour.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPES="$ROOT/js/settings/SettingsScopeRegistry.js"
SUBTABS="$ROOT/js/settings/SettingsSubTabScopes.js"
PROFILES="$ROOT/js/settings/SettingsProfiles.js"
SUITE="$ROOT/tests/qml/osd/timeout_indicator.qml"
GEOMETRY="$ROOT/js/osd/OsdTimeoutIndicator.js"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
CHECK="$ROOT/CHECK.sh"

for file in "$OSD" "$SECTION" "$GROUP" "$CONFIG" "$DEFAULTS" "$SCHEMA" "$APPLY" "$PERSIST" "$RESETS" "$SCOPES" "$SUBTABS" "$PROFILES" "$SUITE" "$RUNNER" "$GEOMETRY"; do
    [[ -s "$file" ]] || { printf 'OSD timeout indicator: missing %s\n' "$file" >&2; exit 1; }
done

prefixes=(volumeOsd playerOsd notificationsDndOsd)
for prefix in "${prefixes[@]}"; do
    keys=("${prefix}ShowTimeoutIndicator" "${prefix}TimeoutIndicatorColor" "${prefix}TimeoutIndicatorStyle" "${prefix}TimeoutIndicatorDirection" "${prefix}TimeoutBackgroundMode" "${prefix}TimeoutBackgroundDirection")
    for key in "${keys[@]}"; do
        case "$key" in
            *ShowTimeoutIndicator) type="bool"; default="false" ;;
            *TimeoutIndicatorColor) type="string"; default="\"\"" ;;
            *TimeoutIndicatorStyle) type="string"; default="\"bar\"" ;;
            *TimeoutIndicatorDirection) type="string"; default="\"clockwise\"" ;;
            *TimeoutBackgroundMode) type="string"; default="\"fade\"" ;;
            *TimeoutBackgroundDirection) type="string"; default="\"left-to-right\"" ;;
        esac
        qsw_assert_contains "$CONFIG" "property $type $key: SettingsDefaults.value(\"$key\")" "$key is declared in Config through canonical defaults"
        qsw_assert_contains "$DEFAULTS" "$key: $default" "$key has its canonical profile default"
        qsw_assert_contains "$PERSIST" "$key:" "$key is serialized in profile snapshots"
        qsw_assert_contains "$RESETS" "$key" "$key is included in OSD reset"
        qsw_assert_contains "$SUBTABS" "$key" "$key belongs to its own OSD subtab"
    done
done

# Notification-card integration is now independently editable per presentation.
for key in volumeOsdIntegrateWithNotifications playerOsdIntegrateWithNotifications notificationsDndOsdIntegrateWithNotifications; do
    qsw_assert_contains "$CONFIG" "property bool $key: SettingsDefaults.value(\"$key\")" "$key is declared through canonical defaults"
    qsw_assert_contains "$DEFAULTS" "$key: false" "$key defaults to the standalone OSD presentation"
    qsw_assert_contains "$PERSIST" "$key: config.$key === true" "$key is serialized independently"
    qsw_assert_contains "$RESETS" "\"$key\"" "$key belongs to OSD reset"
    qsw_assert_contains "$SUBTABS" "$key" "$key belongs to one OSD subtab"
    qsw_assert_contains "$OSD" "Config.$key" "$key is directly bound by SystemOsd"
done
qsw_assert_contains "$PROFILES" 'function migrateLegacyOsdIntegrationSettings(target)' 'legacy global integration setting migrates into per-mode values'
qsw_assert_contains "$PROFILES" 'migrateLegacyOsdIntegrationSettings(legacyOverrides)' 'legacy sparse override migration is registered'
qsw_assert_contains "$PROFILES" 'Object.prototype.hasOwnProperty.call(extras, "osdIntegrateWithNotifications")' 'legacy compact root passthrough is migrated without overriding explicit mode values'
qsw_assert_contains "$PROFILES" 'delete extras.osdIntegrateWithNotifications' 'legacy compact root passthrough is removed after migration'
qsw_assert_contains "$SCHEMA" 'var osdIntegrationPrefixes = ["volumeOsd", "playerOsd", "notificationsDndOsd"]' 'profile schema normalizes per-mode integration values'
qsw_assert_contains "$APPLY" 'var legacyOsdIntegration = typeof o.osdIntegrateWithNotifications === "boolean"' 'direct legacy snapshots retain their previous integration state'
qsw_assert_contains "$APPLY" 'if (typeof o[integrationKey] === "boolean") Config[integrationKey] = o[integrationKey]' 'valid per-mode values override legacy migration while invalid values use the legacy value'
qsw_assert_contains "$SECTION" 'id: volumeOsdIntegrationCheck' 'Volume has a separate notification integration checkbox'
qsw_assert_contains "$SECTION" 'id: playerOsdIntegrationCheck' 'Player has a separate notification integration checkbox'
qsw_assert_contains "$SECTION" 'id: notificationsDndOsdIntegrationCheck' 'DND has a separate notification integration checkbox'
qsw_assert_contains "$OSD" 'root.presentationMode === "media" ? Config.playerOsdIntegrateWithNotifications' 'Player presentation selects only its own integration setting'
qsw_assert_contains "$OSD" 'root.presentationMode === "dnd" ? Config.notificationsDndOsdIntegrateWithNotifications' 'DND presentation selects only its own integration setting'
qsw_assert_contains "$OSD" 'Config.volumeOsdIntegrateWithNotifications' 'Volume presentation selects only its own integration setting'
qsw_assert_not_contains "$CONFIG" 'property bool osdIntegrateWithNotifications:' 'global integration Config property has been retired'
qsw_assert_not_contains "$SECTION" 'osdNotificationsIntegrationCheck' 'shared integration checkbox has been removed'
qsw_assert_not_contains "$OSD" 'Config.osdIntegrateWithNotifications' 'runtime no longer reads a global integration property'

for legacy_key in osdShowTimeoutIndicator osdTimeoutIndicatorColor osdTimeoutIndicatorStyle osdTimeoutIndicatorDirection; do
    if grep -Eiq "(^|[^A-Za-z0-9_])${legacy_key}([^A-Za-z0-9_]|$)" "$CONFIG" "$DEFAULTS" "$OSD" "$SECTION" "$SCOPES" "$SUBTABS" "$RESETS"; then
        printf 'Legacy shared OSD key remains in active runtime/config path: %s\n' "$legacy_key" >&2
        exit 1
    fi
done
qsw_assert_contains "$PROFILES" 'function migrateLegacyOsdTimeoutIndicatorSettings(target)' 'legacy profile migration preserves v1818 values'
qsw_assert_contains "$APPLY" 'if (o[targetOsdKey] === undefined) o[targetOsdKey] = o[legacyOsdKey]' 'legacy full settings fan out without overriding explicit per-mode values'
qsw_assert_contains "$SCHEMA" 'var osdIndicatorPrefixes = ["volumeOsd", "playerOsd", "notificationsDndOsd"]' 'profile schema normalizes all three OSD modes'
qsw_assert_contains "$APPLY" 'var osdIndicatorPrefixes = ["volumeOsd", "playerOsd", "notificationsDndOsd"]' 'profile apply handles all three OSD modes'
qsw_assert_contains "$APPLY" '["bar", "border", "background"].indexOf(String(o[indicatorStyleKey])) >= 0' 'profile apply retains Background style instead of silently reverting to Bar'
qsw_assert_contains "$SCOPES" 'startsWithAny(root, ["volumeOsd", "animationVolumeOsd", "playerOsd"' 'OSD page owns per-mode settings'
for entry in 'volumeOsd:0' 'playerOsd:1' 'notificationsDndOsd:2'; do
    prefix="${entry%%:*}"
    index="${entry##*:}"
    qsw_assert_contains "$SECTION" "configPrefix: \"$prefix\"" "$prefix has a distinct editor instance"
    qsw_assert_contains "$SECTION" "subTabIndex: $index" "$prefix editor is bound to the correct OSD subtab"
    qsw_assert_contains "$SECTION" "indicatorEnabled: Config.${prefix}ShowTimeoutIndicator" "$prefix checkbox reads only its own Config key"
    qsw_assert_contains "$SECTION" "indicatorColor: Config.${prefix}TimeoutIndicatorColor" "$prefix color reads only its own Config key"
    qsw_assert_contains "$SECTION" "indicatorStyle: Config.${prefix}TimeoutIndicatorStyle" "$prefix style reads only its own Config key"
    qsw_assert_contains "$SECTION" "indicatorDirection: Config.${prefix}TimeoutIndicatorDirection" "$prefix frame direction reads only its own Config key"
    qsw_assert_contains "$SECTION" "backgroundMode: Config.${prefix}TimeoutBackgroundMode" "$prefix background mode reads only its own Config key"
    qsw_assert_contains "$SECTION" "backgroundDirection: Config.${prefix}TimeoutBackgroundDirection" "$prefix background direction reads only its own Config key"
    qsw_assert_contains "$SECTION" "onIndicatorEnabledEdited: value => { Config.${prefix}ShowTimeoutIndicator = value" "$prefix checkbox writes only its own Config key"
    qsw_assert_contains "$SECTION" "onIndicatorColorEdited: value => { Config.${prefix}TimeoutIndicatorColor = value" "$prefix color writes only its own Config key"
    qsw_assert_contains "$SECTION" "onIndicatorStyleEdited: value => { Config.${prefix}TimeoutIndicatorStyle = value" "$prefix style writes only its own Config key"
    qsw_assert_contains "$SECTION" "onIndicatorDirectionEdited: value => { Config.${prefix}TimeoutIndicatorDirection = value" "$prefix frame direction writes only its own Config key"
    qsw_assert_contains "$SECTION" "onBackgroundModeEdited: value => { Config.${prefix}TimeoutBackgroundMode = value" "$prefix background mode writes only its own Config key"
    qsw_assert_contains "$SECTION" "onBackgroundDirectionEdited: value => { Config.${prefix}TimeoutBackgroundDirection = value" "$prefix background direction writes only its own Config key"
done
qsw_assert_contains "$GROUP" 'checked: root.indicatorEnabled' 'fixed editor consumes an explicit enable value'
qsw_assert_contains "$GROUP" 'onToggled: root.indicatorEnabledEdited(checked)' 'checkbox changes persist the actual toggled state'
qsw_assert_contains "$GROUP" 'function onIndicatorEnabledChanged()' 'checkbox re-synchronizes when profile state changes'
qsw_assert_contains "$GROUP" 'function onIndicatorStyleChanged()' 'style selector re-synchronizes when profile state changes'
qsw_assert_contains "$GROUP" 'function onIndicatorDirectionChanged()' 'frame direction selector re-synchronizes when profile state changes'
qsw_assert_contains "$GROUP" 'function onBackgroundModeChanged()' 'background mode selector re-synchronizes when profile state changes'
qsw_assert_contains "$GROUP" 'function onBackgroundDirectionChanged()' 'background direction selector re-synchronizes when profile state changes' 
qsw_assert_contains "$GROUP" 'root.indicatorColorEdited(value)' 'fixed color field emits edits instead of retargeting Config dynamically'
qsw_assert_contains "$GROUP" 'root.host.currentPageSubTabIndex === root.subTabIndex' 'each fixed editor is only visible on its own subtab'
if grep -Fq 'timeoutIndicatorPrefix' "$SECTION"; then
    printf 'OSD settings page still retargets a single editor across subtabs\n' >&2
    exit 1
fi
qsw_assert_contains "$OSD" 'root.presentationMode === "media" ? Config.playerOsdShowTimeoutIndicator' 'runtime directly binds the Player indicator toggle'
qsw_assert_contains "$OSD" 'root.presentationMode === "dnd" ? Config.notificationsDndOsdShowTimeoutIndicator' 'runtime directly binds the DND indicator toggle'
qsw_assert_contains "$OSD" 'Config.volumeOsdShowTimeoutIndicator' 'runtime directly binds the Volume indicator toggle'
qsw_assert_not_contains "$OSD" 'Config[root.timeoutIndicatorPrefix' 'runtime avoids dynamic Config indexing for reactive indicator state' 
qsw_assert_contains "$OSD" 'interval: root.timeoutIndicatorEnabled ? 16 : 100' 'smooth cadence follows active per-mode enable'
qsw_assert_contains "$OSD" 'root.timeoutIndicatorStyle === "border"' 'frame rendering follows active per-mode style'
qsw_assert_contains "$OSD" 'root.timeoutIndicatorStyle === "background"' 'background rendering follows active per-mode style'
qsw_assert_contains "$OSD" 'OsdTimeoutIndicator.backgroundGeometry(' 'OSD background fill uses the shared tested geometry helper'
qsw_assert_contains "$GEOMETRY" 'function backgroundGeometry(width, height, inset, fraction, mode, direction)' 'geometry helper exposes a pure calculation for regression tests'
qsw_assert_contains "$GEOMETRY" 'fillDirection === "right-to-left"' 'geometry supports reverse horizontal fill'
qsw_assert_contains "$GEOMETRY" 'fillDirection === "bottom-to-top"' 'geometry supports reverse vertical fill'
qsw_assert_contains "$GEOMETRY" 'opacity: shrinking ? 1 : 0.46 * progress' 'Fade preserves opacity while Shrink stays opaque'
qsw_assert_contains "$OSD" 'onActiveHideDelayChanged:' 'live timeout changes restart the active countdown'
qsw_assert_contains "$OSD" 'root.restartTimeoutCountdown()' 'live timeout changes keep progress and hide timer aligned'
qsw_assert_contains "$GROUP" 'model: ["Уменьшение", "Затухание"]' 'OSD settings expose both background modes'
qsw_assert_contains "$GROUP" 'model: ["Слева направо", "Справа налево", "Сверху вниз", "Снизу вверх"]' 'OSD settings expose all four fill directions'
qsw_assert_contains "$GROUP" 'visible: root.indicatorStyle === "background" && root.backgroundMode === "shrink"' 'direction is visible only for shrinking Background mode'
qsw_assert_contains "$OSD" 'Config.playerOsdTimeoutBackgroundMode' 'Player background mode is directly reactive'
qsw_assert_contains "$OSD" 'Config.notificationsDndOsdTimeoutBackgroundDirection' 'DND background direction is directly reactive'
qsw_assert_contains "$CHECK" 'test_osd_timeout_indicator.sh' 'OSD timeout indicator test is registered in CHECK'
qsw_assert_delimiter_balance "$OSD" 'System OSD QML delimiters'
qsw_assert_delimiter_balance "$GEOMETRY" 'OSD background geometry JS delimiters'
qsw_assert_delimiter_balance "$SECTION" 'OSD settings QML delimiters'
qsw_assert_delimiter_balance "$GROUP" 'OSD per-type editor QML delimiters'
qsw_assert_delimiter_balance "$SUITE" 'OSD timeout QML suite delimiters'
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 10 ]] || {
    echo 'OSD timeout QML suite must contain ten cases' >&2
    exit 1
}
qsw_assert_contains "$SUITE" 'Test.finish("osd-timeout-indicator", 10)' 'OSD timeout QML suite result marker is correct'

bash -n "$RUNNER"
if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit "$status"; }
    printf 'SKIP: OSD timeout QML suite not executed: %s\n' "$binary"
fi
printf 'Per-presentation OSD timeout indicator settings, profile round-trip, migration, persistence, reset and rendering contract: OK\n'
