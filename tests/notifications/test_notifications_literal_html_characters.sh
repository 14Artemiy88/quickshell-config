#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"

source "$ROOT/tests/lib/assertions.sh"
source_file="$FILE"
for needle in \
 'function escapeNotificationText(value)' 'replace(/</g, "&lt;")' 'replace(/>/g, "&gt;")' \
 'replace(/&(?!(?:#\d+|#x[\da-f]+|[a-z][a-z0-9]+);)/gi, "&amp;")' \
 'escapeNotificationText(normalized.slice(lastIndex, match.index))' \
 'escapeNotificationText(normalized.slice(lastIndex))' \
 'const markupPattern = /<\/?(?:b|strong|i|em|u|a|br|html|tt|span)(?=\s|\/?>)[^<>]*>/gi' \
 'root.formatNotificationTag(match[0], linkStyle)' 'textFormat: Text.RichText'; do
 qsw_assert_contains "$source_file" "$needle" "$needle"
done
echo 'notifications literal HTML character escaping: OK'
