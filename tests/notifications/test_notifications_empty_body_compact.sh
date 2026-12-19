#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 'function notificationHasBody(notification)' \
 'String(notification.body || "").trim().length > 0' \
 'visible: root.notificationHasBody(card.notification)' \
 'root.notificationCardHeight(card.measuredSummaryHeight, bodyMeasure.implicitHeight, root.notificationHasBody(notification), card.showsProgressTrack, card.hasNotificationImage, card.hasLeadingVisual, card.effectiveCardPadding, card.effectiveLeadingVisualSize, card.effectiveAppNameFontSize, card.effectiveProgressBarHeight, card.effectiveProgressBarGap)' \
 'return Math.max(leadingVisualMinimum, Math.round(52 * root.notificationUiScale), Math.ceil(summaryTopOffset + measuredSummaryHeight + summaryBottomSpace + progressSpace))' \
 'const summaryBottomSpace = cardPadding' \
 'Math.ceil(contentBottomOffset + imageSpace + bottomSpace + progressSpace)' \
 'if (!hasBody && !hasImage)' \
 'readonly property bool summaryOnly:' \
 'anchors.bottom: card.summaryOnly ? parent.bottom : undefined' \
 'horizontalAlignment: card.summaryOnly ? TextEdit.AlignHCenter : TextEdit.AlignLeft' \
 'verticalAlignment: card.summaryOnly ? TextEdit.AlignVCenter : TextEdit.AlignTop' \
 'height: card.summaryOnly ? summaryText.height : summaryText.contentHeight'; do
 qsw_assert_contains "$FILE" "$needle" "empty notification body contract: $needle"
done
outline_section="$(sed -n '/id: summaryTextOutline/,/id: summaryText$/p' "$FILE")"
[[ "$(grep -c 'horizontalAlignment:' <<< "$outline_section")" -eq 1 ]] || {
 echo 'summary outline must define horizontal alignment exactly once' >&2
 exit 1
}
[[ "$(grep -c 'verticalAlignment:' <<< "$outline_section")" -eq 1 ]] || {
 echo 'summary outline must define vertical alignment exactly once' >&2
 exit 1
}
grep -Fq 'horizontalAlignment: card.summaryOnly ? Text.AlignHCenter : Text.AlignLeft' <<< "$outline_section"
grep -Fq 'verticalAlignment: card.summaryOnly ? Text.AlignVCenter : Text.AlignTop' <<< "$outline_section"
echo 'notifications empty-body compact card: OK'
