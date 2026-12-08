#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
FILE="$ROOT/components/notifications/Notifications.qml"
for token in 'function notificationCardHeight(summaryHeight, bodyHeight, hasBody, hasProgress, hasImage, hasLeadingVisual, paddingOverride, leadingVisualSizeOverride, appNameFontSizeOverride, progressHeightOverride, progressGapOverride)' 'root.notificationCardHeight(card.measuredSummaryHeight, bodyMeasure.implicitHeight, root.notificationHasBody(notification), card.showsProgressTrack, card.hasNotificationImage, card.hasLeadingVisual, card.effectiveCardPadding, card.effectiveLeadingVisualSize, card.effectiveAppNameFontSize, card.effectiveProgressBarHeight, card.effectiveProgressBarGap)' 'Math.ceil(contentBottomOffset + imageSpace + bottomSpace + progressSpace)' 'wrapMode: Text.Wrap' 'wrapMode: TextEdit.Wrap' 'textFormat: Text.RichText' 'textFormat: TextEdit.RichText' 'notificationList.contentHeight' 'screen.height - root.notificationCoordinate(1) - 16'; do qsw_assert_contains "$FILE" "$token" 'adaptive measured notification body height'; done
qsw_assert_not_contains "$FILE" 'anchors.bottom: actionRow.top' 'notification body does not use action-row bottom anchor'
printf 'notifications measured body height: OK\n'
