#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/timer/notification_dispatch_queue.qml"
HELPER="$ROOT/js/timer/TimerRemainingNotification.js"
WIDGET="$ROOT/components/TimerWidget.qml"
CHECK="$ROOT/CHECK.sh"

for file in "$RUNNER" "$SUITE" "$HELPER" "$WIDGET"; do
    [[ -s "$file" ]] || { printf 'Timer notification dispatch suite: missing %s\n' "$file" >&2; exit 1; }
done
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 5 ]] || {
    echo 'Timer notification dispatch suite must contain five cases' >&2; exit 1;
}
qsw_assert_contains "$SUITE" 'i <= 1000' 'dispatch suite coalesces one thousand updates'
qsw_assert_contains "$SUITE" 'Process owns notifier execution' 'dispatch suite checks the single managed worker'
qsw_assert_contains "$WIDGET" 'property var remainingNotificationPendingCommand: []' 'TimerWidget owns one pending request slot'
qsw_assert_contains "$WIDGET" 'TimerRemainingNotification.enqueueLatestDispatch(' 'TimerWidget replaces pending snapshots with the latest full state'
qsw_assert_contains "$WIDGET" 'remainingNotificationProcess.running = true' 'TimerWidget starts the notifier only when the worker is idle'
qsw_assert_delimiter_balance "$SUITE" 'Timer notification dispatch QML delimiters'
qsw_assert_delimiter_balance "$HELPER" 'Timer notification dispatch helper delimiters'
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_timer_notification_dispatch_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || { echo 'Timer notification dispatch QML suite must be registered exactly once' >&2; exit 1; }
bash -n "$RUNNER" "$ROOT/tests/infrastructure/test_timer_notification_dispatch_qml_suite.sh"
if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit 1; }
    printf 'SKIP: Timer notification dispatch QML suite not executed: %s\n' "$binary"
fi
printf 'Timer notification dispatch queue: five cases registered and guarded: OK\n'
