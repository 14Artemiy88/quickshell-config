#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export QSW_TEST_ROOT="$ROOT"
FILE="$ROOT/components/notifications/Notifications.qml"
source "$ROOT/tests/lib/assertions.sh"
source_file="$FILE"
for token in 'import "../.."' 'property var notification: modelData || null' 'visible: notification !== null' 'card.notification ? String(card.notification.appName || "Уведомление") : ""' 'card.notification ? String(card.notification.summary || "") : ""' 'property string formattedBody: notification ? root.formatNotificationBody(notification.body) : ""' 'text: card.formattedBody' 'interval: Config.notificationsShowTimeoutIndicator ? 16 : 100' 'if (card.notification && !card.removalPending) card.notification.dismiss()' 'running: card.notification !== null && !card.removalPending && !card.timeoutExpirationRequested && card.inViewport && !card.pointerHovered && card.effectiveTimeout > 0' 'card.visibleTimeoutElapsed += tickElapsed' 'card.mapToItem(notificationList, 0, 0)' 'card.notification.expire()' 'focusable: root.notificationTextFocusCard !== null'; do
    qsw_assert_contains "$source_file" "$token" 'notification null-safety contract'
done
for token in 'import ".."' '* 1000)) : 1000' 'property var buttonActions:' 'id: actionRow' 'notificationTextContextMenu'; do
    qsw_assert_not_contains "$source_file" "$token" 'forbidden notification fragment'
done
