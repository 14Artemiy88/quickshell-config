#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"
HELPER="$ROOT/js/notifications/NotificationActivation.js"

source "$ROOT/tests/lib/assertions.sh"
source_file="$ROOT/components/notifications/Notifications.qml"
for needle in \
 'String(action.identifier || "") === "default"' \
 'enabled: !card.removalPending' \
 'card.defaultAction !== null || card.senderDesktopEntry !== null' \
 'root.activateNotification(' \
 'function notificationCardHeight(summaryHeight, bodyHeight, hasBody, hasProgress, hasImage, hasLeadingVisual, paddingOverride, leadingVisualSizeOverride, appNameFontSizeOverride, progressHeightOverride, progressGapOverride)' \
 'function onActionsChanged() { root.scheduleTrackedNotificationRefresh(modelData) }'; do
 qsw_assert_contains "$source_file" "$needle" "$needle"
done
qsw_assert_contains "$HELPER" 'if (defaultAction && typeof defaultAction.invoke === "function")' 'protocol default action is handled in the shared activation helper'
qsw_assert_contains "$FILE" 'NotificationActivation.activate(' 'card click delegates to shared activation logic'
qsw_assert_contains "$FILE" 'activation.source === "desktopEntry"' 'only generic fallback owns local dismissal'
qsw_assert_not_contains "$source_file" 'id: actionRow' 'provider action row'
qsw_assert_not_contains "$source_file" 'model: card.buttonActions' 'provider button model'
qsw_assert_not_contains "$source_file" 'function notificationButtonActions(notification)' 'provider action projection'
qsw_assert_not_contains "$source_file" 'property var buttonActions:' 'provider action property'
echo 'notification default action and no-provider-buttons behavior: OK'
