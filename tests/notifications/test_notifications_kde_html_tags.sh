#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
COMPONENT="$ROOT/components/notifications/Notifications.qml"
MARKUP="$ROOT/js/notifications/NotificationMarkup.js"
source "$ROOT/tests/lib/assertions.sh"
qsw_assert_contains "$MARKUP" 'b|strong|i|em|u|a|br|html|tt|span' 'supported KDE/Qt tag subset'
qsw_assert_contains "$MARKUP" 'if (name === "html") return ""' 'outer HTML wrapper is stripped'
qsw_assert_contains "$MARKUP" 'if (name === "tt")' 'tt tags are handled explicitly'
qsw_assert_contains "$MARKUP" 'return isClosing ? "</span>" :' 'tt closing tag is converted to span close'
qsw_assert_contains "$MARKUP" 'font-family: monospace;' 'tt uses controlled monospace styling'
qsw_assert_contains "$COMPONENT" 'return NotificationMarkup.formatTag(root, tag, linkStyle)' 'component delegates tag formatting'
qsw_assert_contains "$COMPONENT" 'escapeNotificationText(normalized.slice(lastIndex, match.index))' 'literal text between tags is escaped'
qsw_assert_contains "$COMPONENT" 'replace(/</g, "&lt;")' 'literal less-than is escaped'
qsw_assert_contains "$COMPONENT" 'replace(/>/g, "&gt;")' 'literal greater-than is escaped'
echo 'notifications KDE/Qt HTML wrapper and tt markup: OK'
