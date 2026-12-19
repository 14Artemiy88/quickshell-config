#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"
ACTIVATION="$ROOT/js/notifications/NotificationActivation.js"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 $'TextEdit {\n                        id: summaryText' \
 $'TextEdit {\n                        id: bodyText' \
 'readOnly: true' \
 'selectByMouse: true' \
 'selectByKeyboard: true' \
 'persistentSelection: true' \
 'textFormat: TextEdit.PlainText' \
 'textFormat: TextEdit.RichText' \
 'id: summaryText' \
 'id: bodyText' \
 'Keys.onPressed: function(event)' \
 'focusable: root.notificationTextFocusCard !== null' \
 'card.summaryTextHovered = hovered' \
 'card.bodyTextHovered = hovered' \
 'root.notificationTextFocusCard = card' \
 'function notificationTextKeyboardFocusIsActive()' \
 'return summaryText.activeFocus || bodyText.activeFocus' \
 'id: notificationTextFocusLossTimer' \
 'id: cardContextMouseArea' \
 'acceptedButtons: Qt.RightButton' \
 ; do
 qsw_assert_contains "$FILE" "$needle" "notification selectable text contract: $needle"
done
qsw_assert_contains "$FILE" 'NotificationActivation.activate(' 'card click continues to use the shared activation helper'
qsw_assert_contains "$ACTIVATION" 'defaultAction.invoke()' 'protocol default action remains available outside text-selection handling'
qsw_assert_contains "$ACTIVATION" 'desktopEntry.execute()' 'desktop fallback remains available outside text-selection handling'
qsw_assert_count "$FILE" 'event.key === Qt.Key_C || event.key === Qt.Key_Insert' 2 'summary and body both explicitly support copy shortcuts'
for needle in 'acceptedMouseButtons:' 'notificationTextContextMenu' 'summaryTextContextArea' 'bodyTextContextArea' 'id: actionRow' 'notificationButtonActions' 'modelData.invoke()' 'hasActions' '(hasActions ? 28 : 0)'; do
 qsw_assert_not_contains "$FILE" "$needle" "obsolete notification context/action UI must stay absent: $needle"
done
echo 'notifications selectable text, copy shortcuts and no-provider-actions contract: OK'
