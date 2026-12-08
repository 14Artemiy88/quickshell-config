#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/notifications/timer_integrated_recovery.qml"
CHECK="$ROOT/CHECK.sh"
for file in "$RUNNER" "$SUITE"; do
    [[ -s "$file" ]] || { printf 'Integrated Timer/Notifications QML suite: missing %s\n' "$file" >&2; exit 1; }
done
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 4 ]] || {
    echo 'Integrated Timer/Notifications QML suite must contain four cases' >&2; exit 1;
}
qsw_assert_contains "$SUITE" 'i < 200' 'suite covers two hundred independent timer identities'
qsw_assert_contains "$SUITE" 'tick <= 100' 'suite stresses one hundred Background updates per timer'
qsw_assert_contains "$SUITE" 'i <= 1000' 'suite covers latest-only dispatch backpressure'
qsw_assert_contains "$SUITE" 'History.preserveReplacementState(' 'suite preserves History state'
qsw_assert_contains "$SUITE" 'Dnd.upsertTimerRemainingSnapshot(' 'suite preserves DND snapshots'
qsw_assert_contains "$SUITE" 'Finished.updateDingState(' 'suite covers exactly-once completion'
qsw_assert_contains "$SUITE" 'Test.finish("timer-notifications-integrated-recovery", 4)' 'suite result marker matches its four cases'
qsw_assert_delimiter_balance "$SUITE" 'integrated Timer/Notifications QML delimiters'
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_notifications_timer_integrated_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" == 1 ]] || { echo 'Integrated Timer/Notifications QML suite guard must be registered exactly once' >&2; exit 1; }
bash -n "$RUNNER" "$ROOT/tests/infrastructure/test_notifications_timer_integrated_qml_suite.sh"
if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit "$status"; }
    printf 'SKIP: integrated Timer/Notifications QML suite not executed: %s\n' "$binary"
fi
printf 'Integrated Timer/Notifications QML suite: four scenarios registered and guarded: PASS\n'
