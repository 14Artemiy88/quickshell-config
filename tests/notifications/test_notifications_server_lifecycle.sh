#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SHELL="$ROOT/shell.qml"
QML="$ROOT/components/notifications/Notifications.qml"
SETTINGS="$ROOT/components/settings/sections/SettingsNotificationsSection.qml"
README="$ROOT/README.md"
qsw_assert_contains "$SHELL" 'Loader {' 'NotificationServer bridge Loader exists'
qsw_assert_contains "$SHELL" 'id: notificationsModuleLoader' 'NotificationServer bridge has stable id'
qsw_assert_contains "$SHELL" 'active: Settings.loaded && shell.notificationSessionBusReady' 'NotificationServer bridge waits until the session bus is verified'
qsw_assert_contains "$SHELL" 'process-wide C++ singleton' 'shell explains process-wide D-Bus owner'
qsw_assert_contains "$SHELL" 'notificationSessionBusProbe' 'shell verifies the session bus before constructing NotificationServer'
qsw_assert_contains "$SHELL" 'notificationSessionBusReady' 'shell gates NotificationServer creation on session-bus readiness'
qsw_assert_contains "$SHELL" 'scripts/notification-server-watchdog' 'shell starts the process-level NotificationServer reconnect watchdog'
qsw_assert_contains "$README" 'notification-server-watchdog' 'README documents process-level D-Bus recovery'
qsw_assert_contains "$SHELL" 'cannot hand the D-Bus name to another daemon at runtime' 'shell documents D-Bus name lifetime'
qsw_assert_contains "$QML" 'keepOnReload: true' 'tracked notifications survive reloads'
qsw_assert_contains "$QML" 'readonly property bool notificationsModuleEnabled: Settings.notifications === true' 'module toggle gates notification UI'
qsw_assert_contains "$QML" 'notificationSurfaceActive: notificationsModuleEnabled' 'disabled module hides popup surface'
qsw_assert_section_contains "$QML" 'function acceptNotification(notification)' 'function ' 'if (!root.notificationsModuleEnabled || !notification) return false' 'disabled module rejects new notifications'
qsw_assert_section_contains "$QML" 'function dismissTrackedNotifications()' 'function ' 'notification.dismiss()' 'disabling module dismisses tracked notifications'
qsw_assert_contains "$QML" 'Instantiator {' 'tracked objects are observed'
qsw_assert_contains "$QML" 'model: notificationServer.trackedNotifications' 'all tracked objects, including DND-hidden ones, are watched'
for property in AppName DesktopEntry AppIcon Summary Body Urgency ExpireTimeout Image Actions HasActionIcons Resident Transient HasInlineReply InlineReplyPlaceholder Hints; do
  qsw_assert_contains "$QML" "function on${property}Changed() { root.scheduleTrackedNotificationRefresh(modelData) }" "replacement watcher observes $property"
done
qsw_assert_contains "$QML" 'Qt.callLater(function()' 'rapid property notifications are coalesced'
qsw_assert_contains "$QML" 'pendingNotificationRefreshIds' 'refresh coalescing uses pending D-Bus IDs'
qsw_assert_contains "$QML" 'NotificationHistory.upsertEntries(' 'replacement refreshes history'
qsw_assert_contains "$QML" 'root.reconcileDndNotifications()' 'replacement refreshes current DND state'
qsw_assert_contains "$SETTINGS" 'org.freedesktop.Notifications' 'settings identify D-Bus service'
qsw_assert_contains "$SETTINGS" 'завершить Quickshell' 'settings explain how to release D-Bus name'
qsw_assert_contains "$README" '### Жизненный цикл NotificationServer и D-Bus' 'README documents server lifecycle'
qsw_assert_contains "$README" 'replacesId' 'README documents Notify replacement'
qsw_assert_contains "$README" 'проверяет пользовательскую session bus' 'README documents the startup bus-readiness check'
qsw_assert_contains "$README" 'экспоненциальной задержкой 1, 2, 4, 8, 16 секунд' 'README documents exponential retry while the session bus starts'
qsw_assert_contains "$README" 'перезапускает именно этот процесс' 'README documents the process-level reconnect recovery'
qsw_assert_contains "$ROOT/README.en.md" 'notification-server-watchdog' 'English README documents process-level D-Bus recovery'
echo 'NotificationServer process lifetime, module gating, reload adoption and replacesId lifecycle: OK'
