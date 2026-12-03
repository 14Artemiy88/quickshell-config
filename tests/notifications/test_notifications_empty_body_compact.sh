#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 'function notificationHasBody(notification)' \
 'String(notification.body || "").trim().length > 0' \
 'visible: root.notificationHasBody(card.notification)' \
 'root.notificationCardHeight(card.measuredSummaryHeight, bodyMeasure.implicitHeight, root.notificationHasBody(notification), Config.notificationsShowProgress && card.progressValue >= 0, card.hasNotificationImage, card.hasLeadingVisual)' \
 'return Math.max(leadingVisualMinimum, Math.round(52 * root.notificationUiScale), Math.ceil(summaryTopOffset + measuredSummaryHeight + summaryBottomSpace + progressSpace))' \
 'const summaryBottomSpace = root.notificationCardPadding' \
 'Math.ceil(contentBottomOffset + imageSpace + bottomSpace + progressSpace)' \
 'if (!hasBody && !hasImage)'; do
 qsw_assert_contains "$FILE" "$needle" "empty notification body contract: $needle"
done
echo 'notifications empty-body compact card: OK'
