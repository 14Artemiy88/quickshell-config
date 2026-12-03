#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"

source "$ROOT/tests/lib/assertions.sh"
source_file="$ROOT/components/notifications/Notifications.qml"
for needle in \
 'const rawValue = hints["value"]' \
 'if (notification === null || notification.hints === null || notification.hints === undefined)' \
 'value < 0 || value > 100' 'Math.floor(value) !== value' \
 'property int progressValue: root.notificationProgressValue(notification)' \
 'card.progressValue >= 0, card.hasNotificationImage, card.hasLeadingVisual)' \
 'visible: Config.notificationsShowProgress && card.progressValue >= 0' \
 'width: parent.width * card.progressValue / 100' 'color: Config.accent' \
 'const progressSpace = hasProgress ? progressBarGap + progressBarHeight : 0' \
 'readonly property int progressBarHeight: Math.max(1, Math.round(5 * root.notificationUiScale))' \
 'readonly property int progressBarGap: Math.round(8 * root.notificationUiScale)'; do
 qsw_assert_contains "$source_file" "$needle" "$needle"
done
echo 'notifications int:value progress bar and adaptive-height wiring: OK'
