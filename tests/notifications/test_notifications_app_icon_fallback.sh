#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"
source "$ROOT/tests/lib/assertions.sh"
SECTION_START='function notificationIconSource(notification)'
SECTION_END='function notificationDefaultAction(notification)'
for needle in \
 'const resolvedExplicitIcon = Quickshell.iconPath(icon, true)' \
 'if (String(resolvedExplicitIcon || "").length > 0)' \
 'if (icon)' \
 'DesktopEntries.byId(desktopEntryId)' \
 'String(notification.desktopEntry || "").trim()' \
 'Quickshell.iconPath(String(desktopEntry.icon), true)' \
 'return Quickshell.iconPath("dialog-information")' \
 '/^(file|qrc|image|https?):/i.test(icon)'; do
 qsw_assert_section_contains "$FILE" "$SECTION_START" "$SECTION_END" "$needle" "notification icon resolution fallback: $needle"
done
qsw_assert_section_before "$FILE" 'function notificationIconSource(notification)' 'function notificationDefaultAction(notification)' 'if (icon)' 'DesktopEntries.byId(desktopEntryId)' 'explicit icon lookup precedes desktop-entry fallback'
echo 'notifications invalid-icon desktop-entry fallback: OK'
