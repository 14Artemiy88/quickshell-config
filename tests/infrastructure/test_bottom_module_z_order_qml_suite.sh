#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/shared-ui/bottom_module_z_order.qml"
HELPER="$ROOT/js/settings/SettingsBottomOrder.js"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -s "$SUITE" && -s "$HELPER" ]] || {
    echo 'Bottom-module z-order QML suite or production helper is missing' >&2
    exit 1
}
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 4 ]] || {
    echo 'Bottom-module z-order QML suite must contain exactly four cases' >&2
    exit 1
}
grep -Fq 'Test.finish("bottom-module-z-order", 4)' "$SUITE" || {
    echo 'Bottom-module z-order QML suite result marker is incorrect' >&2
    exit 1
}
qsw_assert_delimiter_balance "$SUITE" 'Bottom-module z-order QML suite delimiters'
qsw_assert_contains "$HELPER" 'function normalize(order, defaults)' 'QML suite imports the production order normalizer'
qsw_assert_contains "$HELPER" 'function zValue(order, moduleName)' 'QML suite imports the production stacking priority function'
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_bottom_module_z_order_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
    echo 'Bottom-module z-order QML suite must be registered exactly once' >&2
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
    printf 'SKIP: Bottom-module z-order QML suite not executed: %s\n' "$binary"
fi
printf 'Bottom-module z-order QML suite: four production-helper/integration cases registered and guarded: OK\n'
