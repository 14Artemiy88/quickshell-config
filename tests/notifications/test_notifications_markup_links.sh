#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"
MARKUP="$ROOT/js/notifications/NotificationMarkup.js"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 'bodyMarkupSupported: true' \
 'bodyHyperlinksSupported: true' \
 'textFormat: TextEdit.RichText' \
 'clip: true' \
 'text-decoration: underline;' \
 'replace(/\r\n|\r|\n/g, "<br>")' \
 'replace(/</g, "&lt;")' \
 'replace(/>/g, "&gt;")' \
 'onLinkActivated: function(link)' \
 'if (/^(https?:|mailto:)/i.test(url))' \
 'root.notificationCardHeight(card.measuredSummaryHeight, bodyMeasure.implicitHeight, root.notificationHasBody(notification), card.showsProgressTrack, card.hasNotificationImage, card.hasLeadingVisual, card.effectiveCardPadding, card.effectiveLeadingVisualSize, card.effectiveAppNameFontSize, card.effectiveProgressBarHeight, card.effectiveProgressBarGap)'; do
 qsw_assert_contains "$FILE" "$needle" "notification markup/link integration: $needle"
done
qsw_assert_contains "$MARKUP" 'const safeHref = root.escapeNotificationAttribute(href)' 'notification href attribute escaping'
qsw_assert_contains "$MARKUP" 'const safeStyle = root.escapeNotificationAttribute(linkStyle)' 'trusted link style escaping'
qsw_assert_contains "$FILE" 'const markupPattern = /<\/?(?:b|strong|i|em|u|a|br|html|tt|span)' 'only supported markup subset remains enabled'
echo 'notifications markup, links, and literal HTML characters: OK'
