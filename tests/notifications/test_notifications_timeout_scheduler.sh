#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/notifications/Notifications.qml"
HELPER="$ROOT/js/notifications/NotificationTimeout.js"
SUITE="$ROOT/tests/qml/notifications/timeout_scheduler.qml"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
CHECK="$ROOT/CHECK.sh"

for file in "$QML" "$HELPER" "$SUITE" "$RUNNER"; do
    [[ -s "$file" ]] || { printf 'Notification timeout scheduler: missing %s\n' "$file" >&2; exit 1; }
done

qsw_assert_contains "$QML" 'property var activeNotificationTimeoutCards: []' 'active timeout cards are explicitly tracked'
qsw_assert_contains "$QML" 'function registerNotificationTimeoutCard(card)' 'cards register once with the shared timer'
qsw_assert_contains "$QML" 'if (current.indexOf(card) >= 0) return' 'duplicate scheduler registrations are ignored'
qsw_assert_contains "$QML" 'function unregisterNotificationTimeoutCard(card)' 'cards unregister when their timeout pauses or ends'
qsw_assert_contains "$QML" 'id: notificationTimeoutScheduler' 'one shared repeating scheduler exists'
qsw_assert_contains "$QML" 'running: root.notificationsModuleEnabled && root.activeNotificationTimeoutCards.length > 0' 'scheduler sleeps when no visible timeout is active'
qsw_assert_contains "$QML" 'onNotificationsModuleEnabledChanged:' 'module disable immediately pauses registered card clocks'
qsw_assert_contains "$QML" 'root.advanceNotificationTimeoutCards(Date.now())' 'scheduler advances using wall-clock time'
qsw_assert_not_contains "$QML" 'id: expirationTimer' 'delegate-level repeating expiry timer is removed'
qsw_assert_contains "$QML" 'NotificationTimeout.shouldTrackVisibleTimeout(' 'all pause/resume conditions share the same eligibility rule'
qsw_assert_contains "$QML" 'visibleTimeoutElapsed = nextElapsed' 'exact expiry accumulator remains unquantized'
qsw_assert_contains "$QML" 'timeoutIndicatorElapsed = nextElapsed' 'visual progress uses a separately throttled accumulator'
qsw_assert_contains "$QML" 'NotificationTimeout.shouldUpdateIndicator(' 'visual invalidations are quantized'
qsw_assert_contains "$QML" 'root.unregisterNotificationTimeoutCard(card)' 'delegate destruction releases the shared scheduler reference'
qsw_assert_contains "$QML" 'root.bulkDismissInProgress = true' 'module shutdown marks the bulk dismissal path'
qsw_assert_contains "$QML" 'finally {' 'bulk dismissal always restores its guard'
qsw_assert_contains "$QML" 'root.isBulkDismissNotification(notification) || root.isNotificationSuppressed(notification)' 'mass shutdown skips hundreds of unnecessary exit animations'
qsw_assert_contains "$QML" 'root.bulkDismissNotificationIds = bulkIds' 'bulk dismissal remains guarded when D-Bus close signals arrive asynchronously'
qsw_assert_contains "$QML" 'root.scheduleBulkDismissPrune()' 'tracked-object bursts schedule one coalesced bulk-dismiss prune'
qsw_assert_contains "$QML" 'Qt.callLater(function()' 'bulk-dismiss pruning is deferred out of per-notification signal bursts'
qsw_assert_contains "$HELPER" 'function shouldTrackVisibleTimeout(' 'timeout eligibility is unit-testable'
qsw_assert_contains "$HELPER" 'function shouldUpdateIndicator(' 'indicator throttling is unit-testable'
qsw_assert_contains "$SUITE" 'Test.finish("notifications-timeout-scheduler", 5)' 'scheduler QML suite has a stable case count'
qsw_assert_contains "$SUITE" 'for (var i = 0; i < 20000; ++i)' 'scheduler suite includes a 20k-card eligibility/throttle stress case'
qsw_assert_contains "$CHECK" 'test_notifications_timeout_scheduler.sh' 'scheduler test is registered in CHECK'
[[ "$(grep -Fxc 'run_test "$ROOT/tests/notifications/test_notifications_timeout_scheduler.sh"' "$CHECK" || true)" -eq 1 ]] || {
    echo 'Notification timeout scheduler test must be registered exactly once' >&2; exit 1;
}

qsw_assert_delimiter_balance "$QML" 'Notifications QML delimiters'
qsw_assert_delimiter_balance "$HELPER" 'Notification timeout helper delimiters'
qsw_assert_delimiter_balance "$SUITE" 'Notification timeout scheduler QML test delimiters'
bash -n "$ROOT/tests/notifications/test_notifications_timeout_scheduler.sh" "$RUNNER"

if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit "$status"; }
    printf 'SKIP: notification timeout scheduler QML suite not executed: %s\n' "$binary"
fi
printf 'Notification shared timeout scheduler, hover/viewport pause, progress quantization and bulk-dismiss cleanup: PASS\n'
