#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"

source "$ROOT/tests/lib/assertions.sh"
source_file="$ROOT/components/notifications/Notifications.qml"
for needle in \
 'function notificationIsMessenger(notification)' 'telegram|discord|signal|whatsapp|element|matrix|slack|mattermost' \
 'function notificationHasImagePath(notification)' 'root.notificationHasImagePath(notification)' \
 'root.notificationIsMessenger(notification)' 'imageDataLooksLikeLeadingIcon' \
 'id: notificationVisualFrame' 'visible: card.hasLeadingVisual' \
 $'width: card.effectiveLeadingVisualSize\n                        height: card.effectiveLeadingVisualSize' \
 'card.hasLeadingImage && root.notificationIsMessenger(card.notification)' \
 '? Image.PreserveAspectCrop : Image.PreserveAspectFit' \
 'hasLeadingVisual ? effectiveLeadingVisualSize + effectiveCardPadding * 3 : effectiveCardPadding * 2' \
 'card.textColumnLeftMargin' '&& !hasLeadingImage' 'visible: card.hasNotificationImage && status === Image.Ready' \
 'if (card.hasLeadingImage && status === Image.Error)' 'card.appIconSource' 'property bool hasNotificationImage' \
 'source: card.imageSource' 'onImageHintsSnapshotChanged: resolveNotificationImageSource()'; do
 qsw_assert_contains "$source_file" "$needle" "$needle"
done
echo 'notifications common leading image and messenger avatar layout: OK'
