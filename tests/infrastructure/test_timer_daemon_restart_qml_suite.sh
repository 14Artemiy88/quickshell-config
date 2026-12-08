#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/timer/daemon_restart.qml"
HELPER="$ROOT/js/timer/TimerDaemonLifecycle.js"
WIDGET="$ROOT/components/TimerWidget.qml"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -s "$SUITE" && -s "$HELPER" && -s "$WIDGET" ]] || {
    echo 'Timer daemon restart QML suite or production sources are missing' >&2
    exit 1
}
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 3 ]] || {
    echo 'Timer daemon restart QML suite must contain three cases' >&2
    exit 1
}
grep -Fq 'Test.finish("timer-daemon-restart", 3)' "$SUITE" || {
    echo 'Timer daemon restart QML suite result marker is incorrect' >&2
    exit 1
}
qsw_assert_delimiter_balance "$HELPER" 'Timer daemon lifecycle helper delimiters'
qsw_assert_delimiter_balance "$SUITE" 'Timer daemon restart QML suite delimiters'
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_timer_daemon_restart_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
    echo 'Timer daemon restart QML suite must be registered exactly once' >&2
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
    printf 'SKIP: Timer daemon restart QML suite not executed: %s\n' "$binary"
fi
printf 'Timer daemon restart supervision: three QML cases registered and guarded: OK\n'
