#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"

source "$ROOT/tests/lib/assertions.sh"
source_file="$ROOT/components/notifications/Notifications.qml"
for needle in \
 'card.mapToItem(notificationList, 0, 0)' 'const scrollPosition = notificationList.contentY' 'const delegatePosition = card.y' \
 'running: card.notification !== null && !card.removalPending && !card.timeoutExpirationRequested && card.inViewport && !card.pointerHovered && card.effectiveTimeout > 0' \
 'property real visibleTimeoutElapsed: 0' 'card.visibleTimeoutElapsed += tickElapsed' \
 'card.visibleTimeoutLastTick = running ? Date.now() : 0' \
 'if (card.visibleTimeoutElapsed >= timeout && !card.timeoutExpirationRequested)' 'notification.tracked = true'; do
 qsw_assert_contains "$source_file" "$needle" "$needle"
done
echo 'notifications hidden-queue timeout regression: OK'
