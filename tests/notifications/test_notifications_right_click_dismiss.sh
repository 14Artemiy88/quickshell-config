#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
FILE="$ROOT/components/notifications/Notifications.qml"
HELPER="$ROOT/js/notifications/NotificationActivation.js"
start='id: cardContextMouseArea'; end=$'\n                    Item {\n                        id: timeoutIndicatorTrack'
for token in 'anchors.fill: parent' 'acceptedButtons: Qt.RightButton' 'enabled: !root.layoutEditMode && card.notification !== null && !card.removalPending' 'mouse.button === Qt.RightButton' 'card.notification.dismiss()' 'id: cardContextMouseArea'; do qsw_assert_section_contains "$FILE" "$start" "$end" "$token" 'notification right-click dismissal handler'; done
for token in 'id: summaryText' 'id: bodyText' 'enabled: !root.layoutEditMode'; do qsw_assert_contains "$FILE" "$token"; done
for token in 'card.defaultAction.invoke()' 'notificationTextContextMenu'; do qsw_assert_section_not_contains "$FILE" "$start" "$end" "$token" 'right-click must not invoke default action or text menu'; done
for token in 'notificationTextContextMenu' 'summaryTextContextArea' 'bodyTextContextArea' 'acceptedMouseButtons:'; do qsw_assert_not_contains "$FILE" "$token" 'legacy text right-click areas removed'; done
for token in 'acceptedButtons: Qt.LeftButton' 'onClicked: root.activateNotification('; do qsw_assert_section_contains "$FILE" 'id: cardBodyMouseArea' $'\n                    }' "$token" 'body retains left-click default action'; done
qsw_assert_contains "$HELPER" 'defaultAction.invoke()' 'notification default action remains in shared activation helper'
qsw_assert_contains "$FILE" 'NotificationActivation.activate(' 'left-click path delegates to the shared activation helper'
qsw_assert_contains "$FILE" 'id: closeButton'
qsw_assert_contains "$FILE" 'card.notification.dismiss()'
printf 'notification right-click dismissal and existing left-click actions: OK\n'
