#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

NOTIFICATIONS="$ROOT/components/notifications/Notifications.qml"
SECTION="$ROOT/components/settings/sections/SettingsNotificationsSection.qml"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyCore.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SUBTABS="$ROOT/js/settings/SettingsSubTabScopes.js"
TIMEOUT="$ROOT/js/notifications/NotificationTimeout.js"
CHECK="$ROOT/CHECK.sh"
SUITE="$ROOT/tests/qml/notifications/background_timeout_indicator.qml"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"

for file in "$NOTIFICATIONS" "$SECTION" "$CONFIG" "$DEFAULTS" "$PERSIST" "$APPLY" "$SCHEMA" "$RESETS" "$SUBTABS" "$SUITE" "$RUNNER" "$TIMEOUT"; do
    [[ -s "$file" ]] || { printf 'Notification background indicator: missing %s\n' "$file" >&2; exit 1; }
done

qsw_assert_contains "$CONFIG" 'property string notificationsTimeoutIndicatorStyle: SettingsDefaults.value("notificationsTimeoutIndicatorStyle")' 'legacy default remains the thin bar'
qsw_assert_contains "$CONFIG" 'property string notificationsTimeoutBackgroundMode: SettingsDefaults.value("notificationsTimeoutBackgroundMode")' 'legacy full-card behavior remains shrinking fill'
qsw_assert_contains "$CONFIG" 'property string notificationsTimeoutBackgroundDirection: SettingsDefaults.value("notificationsTimeoutBackgroundDirection")' 'legacy full-card direction remains left-to-right'
qsw_assert_contains "$DEFAULTS" 'notificationsTimeoutIndicatorStyle: "bar"' 'new profiles still default to the thin bar'
qsw_assert_contains "$DEFAULTS" 'notificationsTimeoutBackgroundMode: "shrink"' 'new profiles default to the compatible shrink mode'
qsw_assert_contains "$DEFAULTS" 'notificationsTimeoutBackgroundDirection: "left-to-right"' 'new profiles default to the compatible fill direction'
qsw_assert_contains "$PERSIST" 'notificationsTimeoutIndicatorStyle: config.notificationsTimeoutIndicatorStyle' 'selected visual style is serialized'
qsw_assert_contains "$PERSIST" 'notificationsTimeoutBackgroundMode: config.notificationsTimeoutBackgroundMode' 'Background mode is serialized'
qsw_assert_contains "$PERSIST" 'notificationsTimeoutBackgroundDirection: config.notificationsTimeoutBackgroundDirection' 'Background direction is serialized'
qsw_assert_contains "$APPLY" '["bar", "border", "background"].indexOf(notificationIndicatorStyle) >= 0' 'profile application accepts all three visual styles'
qsw_assert_contains "$APPLY" '["shrink", "fade"].indexOf(notificationBackgroundMode) >= 0' 'profile application accepts both Background modes'
qsw_assert_contains "$APPLY" '["left-to-right", "right-to-left", "top-to-bottom", "bottom-to-top"].indexOf(notificationBackgroundDirection) >= 0' 'profile application validates all four Background directions'
qsw_assert_contains "$SCHEMA" 'timeoutIndicatorStyle === "background"' 'profile schema accepts Background style'
qsw_assert_contains "$SCHEMA" 'p.notificationsTimeoutIndicatorStyle = "bar"' 'legacy/invalid profiles fall back to the existing bar'
qsw_assert_contains "$RESETS" '"notificationsTimeoutIndicatorStyle"' 'Notifications reset includes the visual style'
qsw_assert_contains "$RESETS" '"notificationsTimeoutBackgroundMode"' 'Notifications reset includes Background mode'
qsw_assert_contains "$RESETS" '"notificationsTimeoutBackgroundDirection"' 'Notifications reset includes Background direction'
qsw_assert_contains "$SUBTABS" '"notificationsTimeoutIndicatorStyle"' 'style belongs to Notifications scope'
qsw_assert_contains "$SUBTABS" '"notificationsTimeoutBackgroundMode"' 'Background mode belongs to the behavior dirty scope'
qsw_assert_contains "$SUBTABS" '"notificationsTimeoutBackgroundDirection"' 'Background direction belongs to the behavior dirty scope'

qsw_assert_contains "$SECTION" 'model: ["Полоса", "Рамка", "Фон"]' 'settings expose Bar, Frame and Background'
qsw_assert_contains "$SECTION" '"background"][index] || "bar"' 'UI selection writes the exact Background style key'
qsw_assert_contains "$SECTION" 'visible: Config.notificationsTimeoutIndicatorStyle === "border"' 'frame direction is only offered for Frame'
qsw_assert_contains "$SECTION" 'model: ["Уменьшение", "Затухание"]' 'Background exposes Shrink and Fade'
qsw_assert_contains "$SECTION" 'visible: Config.notificationsTimeoutIndicatorStyle === "background"' 'Background controls are only offered for Background style'
qsw_assert_contains "$SECTION" 'visible: Config.notificationsTimeoutIndicatorStyle === "background"' 'Background direction remains inside Background style'
qsw_assert_contains "$SECTION" 'notifications-timeout-background-direction' 'Settings Search includes Background direction'
qsw_assert_contains "$SECTION" 'фон заливка заполнение' 'Settings Search can find Background style'

qsw_assert_contains "$NOTIFICATIONS" 'NotificationTimeout.backgroundIndicatorGeometry(' 'notification Background uses shared shrink/fade geometry'
qsw_assert_contains "$TIMEOUT" 'function backgroundIndicatorGeometry(width, height, fraction, mode, direction)' 'pure Background geometry helper is available for all directions'
qsw_assert_not_contains "$NOTIFICATIONS" 'opacity: 0.40 * card.remainingTimeoutFraction' 'background fill no longer fades away'
qsw_assert_contains "$NOTIFICATIONS" 'String(Config.notificationsTimeoutIndicatorStyle || "bar") === "background"' 'background style renders the full-card tint'
qsw_assert_contains "$NOTIFICATIONS" 'anchors.margins: parent.border.width' 'background fill respects the card border on every edge'
qsw_assert_contains "$NOTIFICATIONS" 'String(Config.notificationsTimeoutIndicatorStyle || "bar") === "bar"' 'thin progress strip renders only for Bar style'
qsw_assert_contains "$NOTIFICATIONS" 'card.remainingTimeoutFraction' 'all visuals reuse the existing expiry accumulator'
qsw_assert_contains "$NOTIFICATIONS" 'Config.notificationsTimeoutBackgroundMode' 'background mode is applied by the notification renderer'
qsw_assert_contains "$NOTIFICATIONS" 'Config.notificationsTimeoutBackgroundDirection' 'background direction is applied by the notification renderer'
qsw_assert_contains "$ROOT/components/osd/SystemOsd.qml" 'OsdTimeoutIndicator.backgroundGeometry(' 'OSD supports both Background fill modes through the shared geometry helper'
qsw_assert_contains "$ROOT/js/osd/OsdTimeoutIndicator.js" 'opacity: shrinking ? 1 : 0.46 * progress' 'OSD Fade keeps the soft opacity treatment while Shrink remains opaque'
qsw_assert_contains "$CONFIG" 'property string volumeOsdTimeoutBackgroundMode: SettingsDefaults.value("volumeOsdTimeoutBackgroundMode")' 'Volume OSD preserves the previous soft-fade treatment by default'
qsw_assert_contains "$CHECK" 'test_notifications_background_timeout_indicator.sh' 'Background indicator test is registered in CHECK'
qsw_assert_delimiter_balance "$SECTION" 'Notifications settings QML delimiters'
qsw_assert_delimiter_balance "$SUITE" 'Notification background indicator QML test delimiters'
bash -n "$RUNNER"
if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit "$status"; }
    printf 'SKIP: notification Background QML suite not executed: %s\n' "$binary"
fi

printf 'Notifications remaining-time Bar/Frame/Background styles, Fade/Shrink modes, four directions, profile normalization, persistence, Reset and rendering contract: PASS\n'
