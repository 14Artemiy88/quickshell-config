#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
source_file="$ROOT/components/notifications/Notifications.qml"
qsw_assert_section_contains "$source_file" 'function notificationHasImagePath(notification)' 'function notificationLocalImagePath(notification)' 'hints["image-path"]'
qsw_assert_section_contains "$source_file" 'function notificationHasImagePath(notification)' 'function notificationLocalImagePath(notification)' 'hints["image_path"]'
qsw_assert_section_contains "$source_file" 'function notificationHasImagePath(notification)' 'function notificationLocalImagePath(notification)' 'return String('
qsw_assert_section_contains "$source_file" 'function notificationHasImagePath(notification)' 'function notificationLocalImagePath(notification)' '.trim().length > 0'
qsw_assert_section_contains "$source_file" 'readonly property bool hasLeadingImage:' 'readonly property bool hasNotificationImage:' 'root.notificationHasImagePath(notification)'
qsw_assert_section_contains "$source_file" 'readonly property bool hasLeadingImage:' 'readonly property bool hasNotificationImage:' 'root.notificationIsMessenger(notification)'
qsw_assert_section_contains "$source_file" 'readonly property bool hasLeadingImage:' 'readonly property bool hasNotificationImage:' 'imageDataLooksLikeLeadingIcon'
qsw_assert_section_contains "$source_file" 'readonly property bool hasLeadingImage:' 'readonly property bool hasNotificationImage:' 'imageSource.length > 0'
qsw_assert_section_contains "$source_file" 'readonly property bool hasLeadingImage:' 'readonly property bool hasNotificationImage:' '!imageLoadFailed'
qsw_assert_contains "$source_file" 'readonly property bool hasLeadingVisual: hasLeadingImage || hasAppIcon'
qsw_assert_contains "$source_file" 'visible: card.hasLeadingVisual'
qsw_assert_contains "$source_file" 'anchors.leftMargin: card.textColumnLeftMargin'
qsw_assert_contains "$source_file" 'hasLeadingVisual ? root.notificationLeadingVisualSize + root.notificationCardPadding * 3 : root.notificationCardPadding * 2'
qsw_assert_section_contains "$source_file" 'readonly property bool hasNotificationImage:' 'function startNotificationEntry()' '!hasLeadingImage'
qsw_assert_contains "$source_file" 'return String(notification.image || "").trim()'
qsw_assert_contains "$source_file" 'visible: card.hasNotificationImage && status === Image.Ready'
printf 'notifications uniform leading visual layout: OK\n'
