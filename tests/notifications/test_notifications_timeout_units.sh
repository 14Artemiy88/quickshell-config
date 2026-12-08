#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"

source "$ROOT/tests/lib/assertions.sh"
source_file="$ROOT/components/notifications/Notifications.qml"
[[ -f "$source_file" ]] || source_file="$ROOT/components/notifications/NotificationCard.qml"
for needle in \
 'interval: Config.notificationsShowTimeoutIndicator ? 16 : 100' 'function notificationTimeout(notification)' \
 'const timeout = Number(effectiveTimeout)' 'visibleTimeoutElapsed = nextElapsed' \
 'nextElapsed >= timeout' 'notificationsDefaultTimeout' 'notificationsCriticalTimeout' \
 'if (timeout === 0) return 0' 'return root.defaultCriticalNotificationTimeout' \
 'NotificationTimeout.shouldTrackVisibleTimeout(' \
 'notification.expire()'; do qsw_assert_contains "$source_file" "$needle" "$needle"; done
qsw_assert_not_contains "$source_file" '* 1000' 'positive expireTimeout must not be scaled again'
qsw_assert_not_contains "$source_file" 'if (card.notification) notification.expire()' 'old one-shot timeout implementation'
echo 'notifications visible-time timeout: OK'
