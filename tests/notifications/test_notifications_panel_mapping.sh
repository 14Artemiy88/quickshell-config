#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"
source "$ROOT/tests/lib/assertions.sh"
PANEL_START=$'PanelWindow {\n        id: popupWindow'
PANEL_END=$'Item {\n            id: notificationContent'
CONTENT_END=$'ListView {\n                id: notificationList'
for needle in \
 'visible: ScreenTopology.surfacesReady && root.notificationPopupScreen !== null' \
 'implicitWidth: root.notificationSurfaceActive ? root.notificationCardWidth : 1' \
 $'if (!root.notificationSurfaceActive)\n                return 1' \
 'onHeightChanged: Settings.notificationsWindowHeight = root.notificationSurfaceActive ? height : 0' \
 'Component.onCompleted: Settings.notificationsWindowHeight = root.notificationSurfaceActive ? height : 0'; do
 qsw_assert_section_contains "$FILE" "$PANEL_START" "$PANEL_END" "$needle" "notification mapped panel contract: $needle"
done
qsw_assert_section_contains "$FILE" "$PANEL_END" "$CONTENT_END" 'visible: root.notificationSurfaceActive' 'notification content visibility is independent of mapped panel'
for needle in \
 'readonly property bool notificationSurfaceActive:' \
 'activeNotificationExitCount > 0 || layoutEditMode'; do
 qsw_assert_contains "$FILE" "$needle" "notification surface activity contract: $needle"
done
qsw_assert_not_contains "$FILE" 'visible: notificationServer.trackedNotifications.values.length > 0' 'per-toast PanelWindow visibility must not re-trigger compositor fades'
echo 'notification PanelWindow remains mapped; idle surface is 1x1; content visibility is controlled independently: OK'
