#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/notifications/sender_activation.qml"
HELPER="$ROOT/js/notifications/NotificationActivation.js"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -s "$SUITE" && -s "$HELPER" ]] || { echo 'Notification sender activation QML suite resources are missing' >&2; exit 1; }
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 19 ]] || { echo 'Notification sender activation suite must contain nineteen cases' >&2; exit 1; }
grep -Fq 'Test.finish("notification-sender-activation", 19)' "$SUITE" || { echo 'Notification sender activation suite result marker is incorrect' >&2; exit 1; }
qsw_assert_delimiter_balance "$SUITE" 'Notification sender activation QML suite delimiters'
qsw_assert_delimiter_balance "$HELPER" 'Notification activation helper delimiters'
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_notifications_sender_activation_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || { echo 'Notification sender activation QML suite must be registered exactly once' >&2; exit 1; }
bash -n "$RUNNER"
if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit 1; }
    printf 'SKIP: Notification sender activation QML suite not executed: %s\n' "$binary"
fi
printf 'Notification sender activation QML suite: nineteen scenarios registered and guarded: OK\n'
