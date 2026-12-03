#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 'function notificationIconSource(notification)' \
 'Quickshell.iconPath(icon, true)' \
 'String(notification.desktopEntry || "").trim()' \
 'DesktopEntries.byId(desktopEntryId)' \
 'Quickshell.iconPath(String(desktopEntry.icon), true)' \
 'return Quickshell.iconPath("dialog-information")' \
 '/^(file|qrc|image|https?):/i.test(icon)' \
 'id: notificationVisualFrame' \
 'visible: card.hasLeadingVisual' \
 'source: card.hasLeadingImage ? card.imageSource : card.appIconSource' \
 'anchors.leftMargin: card.textColumnLeftMargin' \
 'asynchronous: false' \
 'Qt.size(Math.max(1, Math.round(width * 2)), Math.max(1, Math.round(height * 2)))' \
 'id: notificationVisualViewport'; do
 qsw_assert_contains "$FILE" "$needle" "notification application icon rendering: $needle"
done
count="$(grep -Fo 'clip: true' "$FILE" | wc -l)"
[[ "$count" -ge 2 ]] || { echo "notification visual and viewport must both clip (found $count)" >&2; exit 1; }
echo 'notifications application icon rendering: OK'
