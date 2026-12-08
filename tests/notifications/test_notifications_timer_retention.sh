#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/notifications/Notifications.qml"
HISTORY="$ROOT/js/notifications/NotificationHistory.js"
DND="$ROOT/js/notifications/NotificationDnd.js"
LIFECYCLE="$ROOT/js/notifications/NotificationLifecycle.js"
SUITE="$ROOT/tests/qml/notifications/timer_retention.qml"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
CHECK="$ROOT/CHECK.sh"

for file in "$QML" "$HISTORY" "$DND" "$LIFECYCLE" "$SUITE" "$RUNNER"; do
    [[ -s "$file" ]] || { printf 'Timer notification retention: missing %s\n' "$file" >&2; exit 1; }
done

qsw_assert_contains "$QML" 'NotificationHistory.preserveReplacementState(' 'timer progress preserves read state and receipt time'
qsw_assert_contains "$QML" 'NotificationDnd.upsertTimerRemainingSnapshot(' 'timer progress updates DND snapshots in place'
qsw_assert_contains "$QML" 'NotificationLifecycle.upsertSuppressedRecord(' 'DND suppression remains one record per notification ID'
qsw_assert_section_contains "$QML" 'function suppressNotification(notification, resetDeadline)' 'function suppressTrackedNotifications()' 'NotificationHistory.preservedReceiptTime(' 'DND re-suppression retains the original timer receipt time'
qsw_assert_section_contains "$QML" 'function pruneSuppressedNotifications()' 'function expireSuppressedNotifications()' 'root.dndMemoryHistory = NotificationDnd.pruneRecords(root.dndMemoryHistory, tracked)' 'removed tracked timers are pruned from DND memory history'
qsw_assert_contains "$HISTORY" 'function preserveReplacementState(history, pendingEntries, snapshot)' 'history replacement metadata remains explicit'
qsw_assert_contains "$HISTORY" 'function preservedReceiptTime(history, pendingEntries, snapshot)' 'timer event time survives DND suppression cycles'
qsw_assert_contains "$DND" 'function upsertTimerRemainingSnapshot(history, snapshot, limit)' 'DND progress replacement remains bounded'
qsw_assert_contains "$LIFECYCLE" 'function upsertSuppressedRecord(records, notification, now, timeout, resetDeadline)' 'suppression deadlines are stable-ID upserts'
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 4 ]] || {
    echo 'Timer notification retention QML suite must contain four cases' >&2; exit 1;
}
qsw_assert_contains "$SUITE" '10000' 'QML stress suite runs ten thousand progress updates'
qsw_assert_contains "$SUITE" 'DND toggles preserve timer receipt order' 'QML suite covers DND off/on and multi-timer cleanup'
qsw_assert_contains "$SUITE" 'Test.finish("notification-timer-retention", 4)' 'timer retention suite result marker is correct'
registered="$(grep -Fxc 'run_test "$ROOT/tests/notifications/test_notifications_timer_retention.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || { echo 'Timer notification retention test must be registered exactly once' >&2; exit 1; }

qsw_assert_delimiter_balance "$HISTORY" 'Notification history JS delimiters'
qsw_assert_delimiter_balance "$DND" 'Notification DND JS delimiters'
qsw_assert_delimiter_balance "$LIFECYCLE" 'Notification lifecycle JS delimiters'
qsw_assert_delimiter_balance "$SUITE" 'Timer notification retention QML delimiters'
bash -n "$RUNNER" "$ROOT/tests/notifications/test_notifications_timer_retention.sh"
if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit "$status"; }
    printf 'SKIP: timer notification retention QML suite not executed: %s\n' "$binary"
fi
printf 'Long-running timer history/DND retention and bounded cleanup contract: PASS\n'
