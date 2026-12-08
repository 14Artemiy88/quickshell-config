#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 'id: summaryMeasure' \
 'width: card.textColumnWidth' \
 'wrapMode: Text.Wrap' \
 'textFormat: Text.PlainText' \
 'wrapMode: TextEdit.Wrap' \
 'root.notificationCardHeight(card.measuredSummaryHeight, bodyMeasure.implicitHeight, root.notificationHasBody(notification), card.showsProgressTrack, card.hasNotificationImage, card.hasLeadingVisual, card.effectiveCardPadding, card.effectiveLeadingVisualSize, card.effectiveAppNameFontSize, card.effectiveProgressBarHeight, card.effectiveProgressBarGap)' \
 'summaryTopOffset + measuredSummaryHeight + summaryBottomSpace' \
 'summaryTopOffset + measuredSummaryHeight + (measuredSummaryHeight > 0 ? Math.round(3 * root.notificationUiScale) : 0)'; do
 qsw_assert_contains "$FILE" "$needle" "long notification summary contract: $needle"
done
qsw_assert_not_contains "$FILE" 'maximumLineCount: 1' 'summary must not be limited to a single line'
echo 'notifications long summary wrap: OK'
