#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/timer/remaining_progress.qml"
NOTIFICATIONS="$ROOT/components/notifications/Notifications.qml"
WIDGET="$ROOT/components/TimerWidget.qml"
HELPER="$ROOT/js/timer/TimerRemainingNotification.js"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -s "$SUITE" && -s "$NOTIFICATIONS" && -s "$WIDGET" && -s "$HELPER" ]] || {
    echo 'Timer remaining-progress QML suite or production sources are missing' >&2
    exit 1
}
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 7 ]] || {
    echo 'Timer remaining-progress QML suite must contain seven cases' >&2
    exit 1
}
grep -Fq 'Test.finish("timer-remaining-progress", 7)' "$SUITE" || {
    echo 'Timer remaining-progress QML suite result marker is incorrect' >&2
    exit 1
}
qsw_assert_delimiter_balance "$SUITE" 'Timer remaining-progress QML suite delimiters'
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_timer_remaining_progress_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
    echo 'Timer remaining-progress QML suite must be registered exactly once' >&2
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
        exit 1
    }
    printf 'SKIP: Timer remaining-progress QML suite not executed: %s\n' "$binary"
fi
printf 'Timer remaining-progress QML suite: seven cases registered and guarded: OK\n'
