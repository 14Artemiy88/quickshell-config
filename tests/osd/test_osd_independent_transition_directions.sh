#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

VISIBILITY="$ROOT/components/primitives/AnimatedVisibility.qml"
OSD="$ROOT/components/osd/SystemOsd.qml"
SECTION="$ROOT/components/settings/sections/SettingsOsdSection.qml"
DIRECTION_GROUP="$ROOT/components/settings/sections/SettingsOsdTransitionDirections.qml"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyBehaviour.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
CHECK="$ROOT/CHECK.sh"

for file in "$VISIBILITY" "$OSD" "$SECTION" "$DIRECTION_GROUP" "$CONFIG" "$DEFAULTS" "$PERSIST" "$APPLY" "$SCHEMA" "$RESETS" "$SCOPES"; do
    [[ -s "$file" ]] || { printf 'OSD transition directions: missing %s\n' "$file" >&2; exit 1; }
done

for prefix in volumeOsd playerOsd notificationsDndOsd; do
    for suffix in ShowAnimationStyle HideAnimationStyle; do
        key="$prefix$suffix"
        qsw_assert_contains "$CONFIG" "property string $key: SettingsDefaults.value(\"$key\")" "$key is exposed by Config"
        qsw_assert_contains "$DEFAULTS" "$key: \"fade\"" "$key preserves the fade default"
        qsw_assert_contains "$PERSIST" "$key: config.$key" "$key is persisted"
        qsw_assert_contains "$RESETS" "$key" "$key participates in OSD reset"
        qsw_assert_contains "$SCOPES" "$key" "$key belongs to the OSD subtab scope"
        qsw_assert_contains "$SCHEMA" "$suffix" "$suffix is validated in profile schema"
        qsw_assert_contains "$APPLY" "$suffix" "$suffix is applied from profile data"
    done
    qsw_assert_contains "$OSD" "Config.${prefix}ShowAnimationStyle" "$prefix show direction is directly bound at runtime"
    qsw_assert_contains "$OSD" "Config.${prefix}HideAnimationStyle" "$prefix hide direction is directly bound at runtime"
done
qsw_assert_contains "$APPLY" 'var osdTransitionSuffixes = ["ShowAnimationStyle", "HideAnimationStyle"]' 'OSD apply loop uses an explicit suffix array and cannot be parsed as a continuation of the preceding declaration'
qsw_assert_contains "$APPLY" 'osdTransitionSuffixes.forEach(function(suffix) {' 'OSD apply loop iterates its explicit suffix array'

qsw_assert_contains "$VISIBILITY" 'property string showAnimationStyle: ""' 'AnimatedVisibility supports an independent entrance style'
qsw_assert_contains "$VISIBILITY" 'property string hideAnimationStyle: ""' 'AnimatedVisibility supports an independent exit style'
qsw_assert_contains "$VISIBILITY" 'return String(directional || root.animationStyle || "fade")' 'legacy shared animation style remains the fallback'
qsw_assert_contains "$VISIBILITY" 'activeAnimationStyle = root.effectiveStyle(root.shown)' 'the active transition freezes its own directional style'
qsw_assert_contains "$OSD" 'animationStyle: "fade"' 'OSD legacy fallback remains fade when no directional style is configured'
qsw_assert_contains "$OSD" 'readonly property string activeAnimationProfile: root.presentationMode === "media" ? Config.animationPlayerOsdMorphProfile' 'integrated and standalone OSDs use their own per-presentation animation profile'
qsw_assert_contains "$OSD" 'root.presentationMode === "media" ? Config.playerOsdAnimationDuration' 'integrated and standalone OSDs use their own per-presentation duration'
qsw_assert_not_contains "$OSD" 'Config.animationNotificationsVisibilityProfile' 'OSD animation profile is not replaced by the global Notifications profile'
qsw_assert_not_contains "$OSD" 'Config.animationNotificationsMorphDuration' 'OSD duration is not replaced by the global Notifications duration'
qsw_assert_contains "$OSD" 'visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(root.resolvedOsdScreen)' 'OSD layer surfaces stay mapped to avoid compositor map/unmap fades'
qsw_assert_contains "$OSD" 'implicitWidth: root.notificationIntegrationEnabled ? root.notificationCardWidth : 1' 'integrated OSD keeps its final width while idle so horizontal entrance slides retain their travel distance'
qsw_assert_contains "$OSD" 'implicitHeight: root.notificationIntegrationEnabled' 'OSD keeps its final height while idle so vertical entrance slides retain their travel distance'
qsw_assert_not_contains "$OSD" 'if (!root.windowActive) return 1' 'OSD does not collapse its animation surface while idle'
qsw_assert_contains "$OSD" 'showAnimationStyle:' 'OSD supplies an independent entrance style'
qsw_assert_contains "$OSD" 'hideAnimationStyle:' 'OSD supplies an independent exit style'
qsw_assert_contains "$SECTION" 'SettingsOsdTransitionDirections' 'all OSD modes expose direction controls'
qsw_assert_contains "$DIRECTION_GROUP" 'label: "Появление"' 'settings expose entrance direction'
qsw_assert_contains "$DIRECTION_GROUP" 'label: "Скрытие"' 'settings expose exit direction'
qsw_assert_contains "$DIRECTION_GROUP" 'changeKeys: ({ keys: [root.configPrefix + "ShowAnimationStyle", root.configPrefix + "HideAnimationStyle"] })' 'direction controls have their own profile Save/Reset scope'
qsw_assert_contains "$CHECK" 'test_osd_independent_transition_directions.sh' 'test is registered in CHECK'

qsw_assert_delimiter_balance "$VISIBILITY" 'AnimatedVisibility QML delimiters'
qsw_assert_delimiter_balance "$OSD" 'SystemOsd QML delimiters'
qsw_assert_delimiter_balance "$SECTION" 'OSD settings QML delimiters'
qsw_assert_delimiter_balance "$DIRECTION_GROUP" 'OSD direction settings QML delimiters'
printf 'OSD entrance/exit directions: independent per mode, persisted, resettable and separate from Notifications: PASS\n'
