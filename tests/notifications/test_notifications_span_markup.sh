#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
COMPONENT="$ROOT/components/notifications/Notifications.qml"
MARKUP="$ROOT/js/notifications/NotificationMarkup.js"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 'b|strong|i|em|u|a|br|html|tt|span' \
 'const foregroundMatch' 'foreground\s*=' \
 'root.safeNotificationColor(foregroundMatch[2])' \
 'root.safeNotificationColor(backgroundMatch[2])' \
 'const safeHref = root.escapeNotificationAttribute(href)' \
 'const safeStyle = root.escapeNotificationAttribute(linkStyle)' \
 'styles.push("color: " + foreground + ";")' \
 'styles.push("background-color: " + background + ";")' \
 '^(?:normal|bold|bolder|lighter|[1-9]00)$' \
 'sender-supplied font family'; do
 qsw_assert_contains "$MARKUP" "$needle" "$needle"
done
qsw_assert_contains "$COMPONENT" 'function safeNotificationColor(value)' 'safe color validator is provided by the component scope'
qsw_assert_contains "$COMPONENT" 'const markupPattern = /<\/?(?:b|strong|i|em|u|a|br|html|tt|span)' 'only supported tags are passed to the formatter'
echo 'notifications Pango span markup and safe color handling: OK'
