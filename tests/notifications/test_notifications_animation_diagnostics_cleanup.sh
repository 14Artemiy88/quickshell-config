#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
qml="$ROOT/components/notifications/Notifications.qml"
settings="$ROOT/components/settings/sections/SettingsNotificationsSection.qml"
for file in "$qml" "$settings"; do
    qsw_assert_not_contains "$file" 'QSW-NOTIFY-ANIM' 'temporary notification diagnostics are removed'
    qsw_assert_not_contains "$file" 'logNotificationAnimation' 'temporary logger helper/calls are removed'
    qsw_assert_not_contains "$file" 'console.info' 'temporary info logging is removed'
done
for fragment in \
    'function startNotificationEntry()' \
    'function startNotificationExit(trigger)' \
    'card.startNotificationExit("notification-closed")' \
    'card.startNotificationExit("listview-remove")' \
    'RetainableLock {' \
    'ListView.delayRemove = true' \
    'ListView.delayRemove = false' \
    'root.notificationCardAnimationStyle' \
    'root.notificationCardVisibilityDuration' \
    'readonly property bool notificationSurfaceActive:' \
    'visible: ScreenTopology.surfacesReady && root.notificationPopupScreen !== null' \
    'visible: root.notificationSurfaceActive' \
    'implicitWidth: root.notificationSurfaceActive ? root.notificationCardWidth : 1' \
    $'if (!root.notificationSurfaceActive)\n                return 1'; do
    qsw_assert_contains "$qml" "$fragment" 'notification entry/exit and compositor workaround remain'
done
qsw_assert_contains "$settings" 'Config.animationNotificationsVisibilityStyle = values[index]'
qsw_assert_contains "$settings" 'Config.animationNotificationsMorphProfile = value'
printf 'temporary notification diagnostics removed; animation runtime wiring preserved: OK\n'
