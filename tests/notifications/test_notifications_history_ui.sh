#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/notifications/Notifications.qml"
DASH="$ROOT/components/Dashboard.qml"
SHELL_QML="$ROOT/shell.qml"
DND="$ROOT/js/notifications/NotificationDnd.js"
HISTORY="$ROOT/js/notifications/NotificationHistory.js"

qsw_assert_contains "$QML" 'property var notificationHistory: []'
qsw_assert_contains "$QML" 'readonly property int notificationHistoryLimit: Math.max(1, Math.min(200, Number(Config.notificationsHistoryLimit) || 30))'
qsw_assert_contains "$QML" 'function recordNotificationHistory(notification, receivedAt)'
qsw_assert_contains "$QML" 'function acceptNotification(notification)'
qsw_assert_contains "$QML" 'root.recordNotificationHistory(notification, Date.now())'
qsw_assert_contains "$QML" 'NotificationDnd.snapshot(notification, receivedAt || Date.now())'
qsw_assert_contains "$QML" 'NotificationHistory.upsertEntries('
qsw_assert_contains "$HISTORY" 'while (length > maxItems) unlink(head)' 'history is trimmed incrementally to its configured bound'
qsw_assert_not_contains "$QML" 'id: historyWindow' 'history is embedded, not a separate PanelWindow'
qsw_assert_not_contains "$QML" 'property bool historyOpen' 'history is not controlled by a separate window'
qsw_assert_contains "$DASH" 'property bool historyViewActive: false'
qsw_assert_contains "$DASH" 'property var notificationHistoryModel: []'
qsw_assert_contains "$DASH" 'История уведомлений'
qsw_assert_contains "$DASH" 'только в памяти'
qsw_assert_contains "$DASH" 'model: root.filteredNotificationHistoryModel'
qsw_assert_contains "$DASH" 'section.property: "appGroup"'
qsw_assert_contains "$DASH" 'notificationHistoryUnreadCount'
qsw_assert_contains "$DASH" 'История · '
qsw_assert_contains "$DASH" 'непрочитанных'
qsw_assert_contains "$DASH" 'enabled: root.open && root.historyViewActive'
qsw_assert_contains "$DASH" 'signal historyRequested()'
qsw_assert_contains "$DASH" 'signal historyEntryDeleteRequested(string entryId)'
qsw_assert_contains "$DASH" 'root.historyEntryDeleteRequested(String(modelData.id || ""))'
qsw_assert_contains "$DASH" 'id: notificationsHistoryButton'
qsw_assert_contains "$DASH" 'root.historyRequested()'
qsw_assert_contains "$DASH" 'visible: Settings.notifications && root.notificationHistoryModel.length > 0'
qsw_assert_contains "$DASH" 'Behavior on opacity'
qsw_assert_contains "$DASH" 'transform: Translate'
qsw_assert_contains "$SHELL_QML" 'notificationHistoryModel: notificationsModuleLoader.item ? notificationsModuleLoader.item.notificationHistoryGrouped : []'
qsw_assert_contains "$SHELL_QML" 'onHistoryRequested:'
qsw_assert_contains "$SHELL_QML" 'markNotificationHistoryRead()'
qsw_assert_contains "$SHELL_QML" 'onHistoryEntryDeleteRequested:'
qsw_assert_contains "$SHELL_QML" 'removeNotificationHistoryEntry(entryId)'
qsw_assert_contains "$DND" 'function snapshot(notification, receivedAt)'
qsw_assert_contains "$HISTORY" 'function groupedEntries(history)'
qsw_assert_contains "$HISTORY" 'function unreadCount(history)'
qsw_assert_contains "$HISTORY" 'function markAllRead(history)'
qsw_assert_contains "$QML" 'snapshot.unread = true'
echo 'Notification history capture, configurable bounded memory storage, embedded Dashboard view: OK'
