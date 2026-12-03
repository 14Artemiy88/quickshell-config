#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 'imageSupported: true' \
 'property string imageSource: ""' \
 'function resolveNotificationImageSource()' \
 'property string imageHintsSnapshot:' \
 'onImageHintsSnapshotChanged: resolveNotificationImageSource()' \
 'return "file://" + rawPath' \
 'function notificationLocalImagePath(notification)' \
 'test -f' \
 'test -r' \
 'if (exitCode === 0 && candidateSource.length > 0)' \
 'Quickshell.iconPath(rawPath, true)' \
 'return String(notification.image || "").trim()' \
 'id: bodyImage' \
 'source: card.imageSource' \
 'fillMode: Image.PreserveAspectFit' \
 'asynchronous: false' \
 'if (status === Image.Error)' \
 'card.imageLoadFailed = true' \
 'const imageSpace = hasImage ? notificationImageGap + notificationImageHeight : 0'; do
 qsw_assert_contains "$FILE" "$needle" "notification image hint: $needle"
done
qsw_assert_contains "$FILE" $'anchors.top: card.hasNotificationImage\n                            ? bodyImage.bottom' 'progress layout follows image preview when present'
echo 'notifications image-path/image-data preview and adaptive height: OK'
