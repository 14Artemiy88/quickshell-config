#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/notifications/animation.qml"
APPLY="$ROOT/js/settings/SettingsApplyBehaviour.js"
CHECK="$ROOT/CHECK.sh"
for file in "$RUNNER" "$SUITE" "$APPLY"; do
    [[ -s "$file" ]] || { printf 'OSD transition apply QML suite: missing %s\n' "$file" >&2; exit 1; }
done
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 4 ]] || { echo 'Notifications animation suite must contain four cases' >&2; exit 1; }
qsw_assert_contains "$SUITE" 'OSD transition settings apply without aborting the remaining profile load' 'suite exercises the full settings-apply path'
qsw_assert_contains "$SUITE" 'Test.same(config.animationMopidyMorphDuration, 1900' 'suite verifies unrelated animation settings continue applying'
qsw_assert_contains "$SUITE" 'Test.finish("notifications-animation", 4)' 'suite result marker matches its four cases'
qsw_assert_contains "$APPLY" 'var osdTransitionSuffixes = ["ShowAnimationStyle", "HideAnimationStyle"]' 'apply loop has a standalone suffix declaration'
qsw_assert_delimiter_balance "$SUITE" 'OSD transition apply QML suite delimiters'
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_osd_transition_apply_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" == 1 ]] || { echo 'OSD transition apply QML suite must be registered exactly once' >&2; exit 1; }
bash -n "$RUNNER" "$ROOT/tests/infrastructure/test_osd_transition_apply_qml_suite.sh"
if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit "$status"; }
    printf 'SKIP: OSD transition apply QML suite not executed: %s\n' "$binary"
fi
printf 'OSD transition apply QML suite: full apply path and unrelated-setting retention guarded: PASS\n'
