#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 $'HoverHandler {\n                        id: cardHoverHandler' \
 'readonly property bool pointerHovered: cardHoverHandler.hovered' \
 'NotificationTimeout.shouldTrackVisibleTimeout(' \
 $'inViewport,\n                            pointerHovered,' \
 'property real visibleTimeoutElapsed: 0' \
 'visibleTimeoutElapsed = nextElapsed' \
 'visibleTimeoutLastTick = Date.now()' \
 'NotificationTimeout.remainingFraction(timeoutIndicatorElapsed, effectiveTimeout)' \
 'effectiveTimeout'; do
 qsw_assert_contains "$FILE" "$needle" "notification hover/timeout contract: $needle"
done
qsw_assert_count "$FILE" 'visibleTimeoutElapsed = 0' 1 'hovering must not reset elapsed timeout'
qsw_assert_not_contains "$FILE" 'onHoveredChanged: card.visibleTimeoutElapsed = 0' 'hover must not reset countdown'
echo 'notification hover pause and shared visible-time countdown: OK'
