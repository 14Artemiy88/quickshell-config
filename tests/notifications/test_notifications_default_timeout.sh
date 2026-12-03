#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"

source "$ROOT/tests/lib/assertions.sh"
source_file="$ROOT/components/notifications/Notifications.qml"
for needle in \
 'readonly property int defaultNotificationTimeout: Math.max(0, Math.round(Number(Config.notificationsDefaultTimeout) || 0))' \
 'readonly property int defaultCriticalNotificationTimeout: Math.max(0, Math.round(Number(Config.notificationsCriticalTimeout) || 0))' \
 'function notificationTimeout(notification)' 'if (!isFinite(timeout))' \
 '? root.defaultCriticalNotificationTimeout : root.defaultNotificationTimeout' \
 'if (timeout === 0) return 0' 'if (timeout > 0) return timeout' \
 'return root.defaultCriticalNotificationTimeout' 'return root.defaultNotificationTimeout' \
 'property real effectiveTimeout: root.notificationTimeout(notification)' \
 'running: card.notification !== null && !card.removalPending && !card.timeoutExpirationRequested && card.inViewport && !card.pointerHovered && card.effectiveTimeout > 0' \
 'const timeout = card.effectiveTimeout'; do
 qsw_assert_contains "$source_file" "$needle" "$needle"
done
echo 'notifications default timeout policy: OK'
