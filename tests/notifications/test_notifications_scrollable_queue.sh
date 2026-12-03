#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"

source "$ROOT/tests/lib/assertions.sh"
source_file="$ROOT/components/notifications/Notifications.qml"
for needle in \
 'interactive: true' 'boundsBehavior: Flickable.StopAtBounds' \
 'policy: notificationList.contentHeight > notificationList.height' 'ScrollBar.AlwaysOn : ScrollBar.AlwaysOff' \
 'acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad' 'notificationList.contentY - delta' \
 'card.mapToItem(notificationList, 0, 0)' 'notificationList.contentY' 'property real visibleTimeoutElapsed: 0' \
 'running: card.notification !== null && !card.removalPending && !card.timeoutExpirationRequested && card.inViewport && !card.pointerHovered && card.effectiveTimeout > 0' \
 'repeat: true' 'notification.tracked = true'; do
 qsw_assert_contains "$source_file" "$needle" "$needle"
done
echo 'notifications scrollable queue and off-screen timeout: OK'
