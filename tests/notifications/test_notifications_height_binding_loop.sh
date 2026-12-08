#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
FILE="$ROOT/components/notifications/Notifications.qml"
for token in 'property string formattedBody: notification ? root.formatNotificationBody(notification.body) : ""' 'id: bodyMeasure' 'width: card.textColumnWidth' 'root.notificationCardHeight(card.measuredSummaryHeight, bodyMeasure.implicitHeight, root.notificationHasBody(notification), card.showsProgressTrack, card.hasNotificationImage, card.hasLeadingVisual, card.effectiveCardPadding, card.effectiveLeadingVisualSize, card.effectiveAppNameFontSize, card.effectiveProgressBarHeight, card.effectiveProgressBarGap)' 'text: card.formattedBody' 'textFormat: Text.RichText'; do qsw_assert_contains "$FILE" "$token"; done
qsw_assert_not_contains "$FILE" 'notificationCardHeight(bodyText.implicitHeight' 'measurement must not depend on visible body Text item'
qsw_assert_window_not_contains "$FILE" 'height: notification !== null ? root.notificationCardHeight(' 600 'bodyText.y' 'height binding must not depend on body y position'
qsw_assert_window_not_contains "$FILE" 'height: notification !== null ? root.notificationCardHeight(' 600 'summaryText.y' 'height binding must not depend on summary y position'
printf 'notifications height binding loop regression: OK\n'
