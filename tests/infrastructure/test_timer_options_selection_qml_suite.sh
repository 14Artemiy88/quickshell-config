#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/timer/options_selection.qml"
HELPER="$ROOT/js/timer/TimerOptionsSelection.js"
MOUSE_ACTIONS="$ROOT/js/timer/TimerMouseActions.js"
WIDGET="$ROOT/components/TimerWidget.qml"
OPTIONS="$ROOT/components/TimerOptions.qml"
SHELL="$ROOT/shell.qml"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -s "$SUITE" && -s "$HELPER" && -s "$MOUSE_ACTIONS" && -s "$WIDGET" && -s "$OPTIONS" && -s "$SHELL" ]] || {
    echo 'Timer options selection QML suite or production sources are missing' >&2
    exit 1
}
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 18 ]] || {
    echo 'Timer options selection QML suite must contain eighteen cases' >&2
    exit 1
}
grep -Fq 'Test.finish("timer-options-selection", 18)' "$SUITE" || {
    echo 'Timer options selection QML suite result marker is incorrect' >&2
    exit 1
}
qsw_assert_delimiter_balance "$HELPER" 'Timer options selection helper delimiters'
qsw_assert_delimiter_balance "$MOUSE_ACTIONS" 'Timer mouse action helper delimiters'
qsw_assert_delimiter_balance "$SUITE" 'Timer options selection QML suite delimiters'
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_timer_options_selection_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
    echo 'Timer options selection QML suite must be registered exactly once' >&2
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
    printf 'SKIP: Timer options selection QML suite not executed: %s\n' "$binary"
fi
printf 'Timer options selection QML suite: eighteen cases registered and guarded: OK\n'
