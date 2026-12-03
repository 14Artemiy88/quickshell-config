#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
FILE="$ROOT/components/notifications/Notifications.qml"
for pair in \
  'property var notificationTextFocusCard: null|focus card state' \
  'focusable: root.notificationTextFocusCard !== null|transient focusable window' \
  'function notificationTextKeyboardFocusIsActive()|keyboard focus helper' \
  'return summaryText.activeFocus || bodyText.activeFocus|actual TextEdit targets' \
  'id: notificationTextFocusLossTimer|deferred focus loss' \
  'interval: 100|focus delay' \
  'card.notificationTextFocusSessionHadFocus = false|focus-session reset' \
  'root.notificationTextFocusDeniedCard = card|focus denial state' \
  'root.notificationTextFocusDeniedCard === card|scoped focus denial' \
  'if (card.summaryTextHovered || card.bodyTextHovered|hover guard' \
  'summaryTextHoverHandler|hover handlers'; do
  needle="${pair%%|*}"; label="${pair#*|}"
  qsw_assert_contains "$FILE" "$needle" "$label"
done
for needle in 'WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand' 'onActiveChanged:' 'notificationTextContextMenu'; do
  qsw_assert_not_contains "$FILE" "$needle" "obsolete notification focus pattern: $needle"
done
qsw_assert_regex_count "$FILE" 'Keys\.onPressed: function\(event\)' 2 'two keyboard handlers are required'
qsw_assert_count "$FILE" 'event.key === Qt.Key_C || event.key === Qt.Key_Insert' 2 'copy keyboard shortcuts'
qsw_assert_count "$FILE" 'if (String(selectedText || "").length > 0) copy()' 2 'copy only selected text'
printf 'notification selectable text obtains transient keyboard focus and copies with Ctrl+C: OK\n'
