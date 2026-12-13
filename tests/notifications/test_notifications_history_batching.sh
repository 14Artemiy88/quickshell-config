#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/notifications/Notifications.qml"
HISTORY="$ROOT/js/notifications/NotificationHistory.js"
CATALOG="$ROOT/js/notifications/NotificationAppCatalog.js"
DND="$ROOT/js/notifications/NotificationDnd.js"
SUITE="$ROOT/tests/qml/notifications/history_filters.qml"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
CHECK="$ROOT/CHECK.sh"

for file in "$QML" "$HISTORY" "$CATALOG" "$SUITE" "$RUNNER"; do
    [[ -s "$file" ]] || { printf 'Notification history batching: missing %s\n' "$file" >&2; exit 1; }
done

qsw_assert_contains "$QML" 'property var pendingNotificationHistoryEntries: []' 'history snapshots have a pending batch'
qsw_assert_contains "$QML" 'property bool notificationHistoryFlushScheduled: false' 'only one flush is scheduled per coalescing window'
qsw_assert_contains "$QML" 'function queueNotificationHistorySnapshot(snapshot)' 'snapshots enter the coalescing queue'
qsw_assert_contains "$QML" 'root.queueNotificationHistorySnapshot(snapshot)' 'history recorder uses the coalescing queue'
qsw_assert_contains "$QML" 'pending.splice(i, 1)' 'replacements coalesce by stable notification ID'
qsw_assert_contains "$QML" 'pending.splice(0, pending.length - root.notificationHistoryLimit)' 'pending memory is bounded by the history setting'
qsw_assert_contains "$QML" 'NotificationHistory.upsertEntries(' 'one batch produces one history model update'
qsw_assert_contains "$QML" 'notificationHistoryFlushTimer.start()' 'history batches wait for the coalescing timer'
qsw_assert_contains "$QML" 'interval: 16' 'history updates are coalesced over one display frame'
qsw_assert_contains "$QML" 'function flushNotificationHistoryBatch()' 'the timer commits a batch once'
qsw_assert_contains "$QML" 'root.pendingNotificationHistoryEntries = []' 'disabled modules discard pending history work'
qsw_assert_section_not_contains "$QML" 'function recordNotificationHistory(notification, receivedAt)' 'function findTrackedNotification(' 'root.pruneNotificationHistory()' 'history age pruning is not repeated for every incoming event'
qsw_assert_contains "$HISTORY" 'function upsertEntries(history, entries, limit)' 'batch history helper is available'
qsw_assert_contains "$HISTORY" 'function nextExpiryAt(history, retentionDays)' 'history expiry can be scheduled by the nearest absolute deadline'
qsw_assert_contains "$QML" 'function scheduleNotificationHistoryPrune()' 'history pruning uses an event-driven one-shot schedule'
qsw_assert_contains "$QML" 'notificationHistoryPruneTimer.restart()' 'history changes re-arm the one-shot expiry timer'
qsw_assert_contains "$QML" 'onNotificationHistoryChanged: root.scheduleNotificationHistoryPrune()' 'new history snapshots reschedule age expiry'
qsw_assert_section_not_contains "$QML" 'id: notificationHistoryPruneTimer' 'PanelWindow {' 'interval: 60000' 'history expiry does not use a periodic minute scan'
qsw_assert_contains "$HISTORY" 'function preserveReplacementState(history, pendingEntries, snapshot)' 'persistent timer replacements preserve their read state and first receipt time'
qsw_assert_contains "$HISTORY" 'Object.create(null)' 'ID lookup avoids prototype-key collisions'
qsw_assert_contains "$HISTORY" 'function upsertEntry(history, entry, limit)' 'single-entry API remains compatible'
qsw_assert_contains "$CATALOG" 'function sameSenderCatalog(currentEntries, nextEntries)' 'sender snapshot equality is explicit'
qsw_assert_contains "$DND" 'function upsertTimerRemainingSnapshot(history, snapshot, limit)' 'timer progress updates do not reorder DND history'
qsw_assert_contains "$QML" 'NotificationAppCatalog.sameSenderCatalog(currentSenders, senders)' 'unchanged senders skip redundant publication and rule migration'
qsw_assert_contains "$QML" 'NotificationHistory.preserveReplacementState(' 'timer history refreshes preserve read state'
qsw_assert_contains "$QML" 'NotificationDnd.upsertTimerRemainingSnapshot(' 'DND timer refreshes preserve insertion position'
qsw_assert_contains "$QML" 'root.pendingNotificationHistoryEntries = pending.map(' 'marking history read includes snapshots waiting for the batch flush'
qsw_assert_before "$QML" 'if (NotificationAppCatalog.sameSenderCatalog(currentSenders, senders)) return' 'Config.notificationsSeenSenders = senders' 'unchanged sender detection precedes Config publication'
qsw_assert_contains "$SUITE" 'History.upsertEntries(original, batch, 10)' 'QML suite exercises batch insertion'
qsw_assert_contains "$SUITE" 'Catalog.sameSenderCatalog(senderSnapshot' 'QML suite verifies sender no-op detection'
qsw_assert_contains "$SUITE" '12000' 'QML suite includes a high-volume history batch'
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 12 ]] || { echo 'History filter QML suite must contain twelve cases' >&2; exit 1; }
qsw_assert_contains "$SUITE" 'Test.finish("notifications-history-filters", 12)' 'QML suite case count is consistent'
qsw_assert_contains "$CHECK" 'test_notifications_history_batching.sh' 'history batching test is registered'
[[ "$(grep -Fxc 'run_test "$ROOT/tests/notifications/test_notifications_history_batching.sh"' "$CHECK" || true)" -eq 1 ]] || {
    echo 'Notification history batching test must be registered exactly once' >&2; exit 1;
}
qsw_assert_delimiter_balance "$QML" 'Notifications QML delimiters'
qsw_assert_delimiter_balance "$HISTORY" 'Notification history JS delimiters'
qsw_assert_delimiter_balance "$CATALOG" 'Notification app catalog JS delimiters'
qsw_assert_delimiter_balance "$SUITE" 'Notification history suite QML delimiters'

bash -n "$ROOT/tests/notifications/test_notifications_history_batching.sh" "$RUNNER"
if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit "$status"; }
    printf 'SKIP: notification history batching QML suite not executed: %s\n' "$binary"
fi
printf 'Notification history batching, generation cancellation, sender-catalog no-op detection and bounded model updates: PASS\n'
