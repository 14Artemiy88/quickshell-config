#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 'function notificationHasSummary(notification)' \
 'String(notification.summary || "").trim().length > 0' \
 'property real measuredSummaryHeight: root.notificationHasSummary(notification) ? summaryMeasure.implicitHeight : 0' \
 'visible: root.notificationHasSummary(card.notification)' \
 'Config.notificationsShowAppName !== false ? appLabel.bottom : parent.top' \
 'summaryTopOffset + measuredSummaryHeight + (measuredSummaryHeight > 0 ? Math.round(3 * root.notificationUiScale) : 0)' \
 'return Math.max(minimumCardHeight, Math.ceil(contentBottomOffset + imageSpace + bottomSpace + progressSpace))' \
 'root.notificationCardHeight(card.measuredSummaryHeight, bodyMeasure.implicitHeight, root.notificationHasBody(notification), card.showsProgressTrack, card.hasNotificationImage, card.hasLeadingVisual, card.effectiveCardPadding, card.effectiveLeadingVisualSize, card.effectiveAppNameFontSize, card.effectiveProgressBarHeight, card.effectiveProgressBarGap)'; do
 qsw_assert_contains "$FILE" "$needle" "empty notification summary contract: $needle"
done
echo 'notifications empty-summary compact card: OK'
