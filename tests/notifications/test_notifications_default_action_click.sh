#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"

source "$ROOT/tests/lib/assertions.sh"
source_file="$ROOT/components/notifications/Notifications.qml"
for needle in \
 'String(action.identifier || "") === "default"' \
 'if (card.defaultAction && typeof card.defaultAction.invoke === "function")' \
 'enabled: card.defaultAction !== null && !card.removalPending' \
 'function notificationCardHeight(summaryHeight, bodyHeight, hasBody, hasProgress, hasImage, hasLeadingVisual, paddingOverride, leadingVisualSizeOverride, appNameFontSizeOverride, progressHeightOverride, progressGapOverride)' \
 'function onActionsChanged() { root.scheduleTrackedNotificationRefresh(modelData) }'; do
 qsw_assert_contains "$source_file" "$needle" "$needle"
done
qsw_assert_not_contains "$source_file" 'id: actionRow' 'provider action row'
qsw_assert_not_contains "$source_file" 'model: card.buttonActions' 'provider button model'
qsw_assert_not_contains "$source_file" 'function notificationButtonActions(notification)' 'provider action projection'
qsw_assert_not_contains "$source_file" 'property var buttonActions:' 'provider action property'
echo 'notification default action and no-provider-buttons behavior: OK'
