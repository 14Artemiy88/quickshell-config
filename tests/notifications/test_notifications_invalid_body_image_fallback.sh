#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 'import Quickshell.Io' \
 'function notificationLocalImagePath(notification)' \
 'property string imageSource: ""' \
 'property string pendingImageSource: ""' \
 'const localPath = root.notificationLocalImagePath(notification)' \
 'imagePathValidationProcess.running = true' \
 'rawPath.startsWith("/")' \
 'test -f' \
 'test -r' \
 'card.pendingImagePath]' \
 'if (exitCode === 0 && candidateSource.length > 0)' \
 'card.imageSource = candidateSource' \
 'card.imageLoadFailed = true' \
 'if (status === Image.Error)' \
 'Quickshell.iconPath(rawPath, true)' \
 'return String(checkedIconSource || "")' \
 'return String(notification.image || "").trim()' \
 'id: bodyImage' \
 'fillMode: Image.PreserveAspectFit' \
 'const imageSpace = hasImage ? notificationImageGap + notificationImageHeight : 0'; do
 qsw_assert_contains "$FILE" "$needle" "notification invalid image fallback: $needle"
done
qsw_assert_contains "$FILE" $'anchors.top: card.hasNotificationImage\n                            ? bodyImage.bottom' 'progress track follows successful body image'
echo 'notifications invalid image path fallback: OK'
