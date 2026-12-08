#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/timer/finished_notification_delivery.qml"
HELPER="$ROOT/js/timer/TimerFinishedNotification.js"
WIDGET="$ROOT/components/TimerWidget.qml"
SHELL="$ROOT/shell.qml"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -s "$SUITE" && -s "$HELPER" && -s "$WIDGET" && -s "$SHELL" ]] || {
    echo 'Timer finished-notification QML suite or production sources are missing' >&2
    exit 1
}
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 12 ]] || {
    echo 'Timer finished-notification QML suite must contain twelve cases' >&2
    exit 1
}
grep -Fq 'Test.finish("timer-finished-notification-delivery", 12)' "$SUITE" || {
    echo 'Timer finished-notification QML suite result marker is incorrect' >&2
    exit 1
}
grep -Fq 'TimerFinishedNotification.updateDingState(root.dingState, items)' "$WIDGET" || {
    echo 'TimerWidget does not track completion across the full timer snapshot' >&2
    exit 1
}
grep -Fq 'const visible = (items || []).slice(0, 5)' "$WIDGET" || {
    echo 'TimerWidget five-row visual limit is missing' >&2
    exit 1
}
grep -Fq 'function systemNotificationCommand(body)' "$HELPER" || {
    echo 'Finished-timer system notification command helper is missing' >&2
    exit 1
}
qsw_assert_delimiter_balance "$HELPER" 'Timer finished-notification helper delimiters'
qsw_assert_delimiter_balance "$SUITE" 'Timer finished-notification QML suite delimiters'
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_timer_finished_notification_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
    echo 'Timer finished-notification QML suite must be registered exactly once' >&2
    exit 1
}
bash -n "$RUNNER"
if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || {
        printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2
        exit "$status"
    }
    printf 'SKIP: Timer finished-notification QML suite not executed: %s\n' "$binary"
fi
printf 'Timer finished-notification delivery: twelve cases registered and guarded: OK\n'
