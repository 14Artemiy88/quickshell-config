#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 $'HoverHandler {\n                        id: cardHoverHandler' \
 'readonly property bool pointerHovered: cardHoverHandler.hovered' \
 '&& card.inViewport && !card.pointerHovered && card.effectiveTimeout > 0' \
 'card.inViewport && !card.pointerHovered' \
 'property real visibleTimeoutElapsed: 0' \
 'card.visibleTimeoutElapsed += tickElapsed' \
 'card.visibleTimeoutLastTick = running ? Date.now() : 0' \
 'NotificationTimeout.remainingFraction(visibleTimeoutElapsed, effectiveTimeout)' \
 'card.effectiveTimeout > 0'; do
 qsw_assert_contains "$FILE" "$needle" "notification hover/timeout contract: $needle"
done
qsw_assert_count "$FILE" 'visibleTimeoutElapsed = 0' 1 'hovering must not reset elapsed timeout'
qsw_assert_not_contains "$FILE" 'onHoveredChanged: card.visibleTimeoutElapsed = 0' 'hover must not reset countdown'
echo 'notification hover pause and shared visible-time countdown: OK'
