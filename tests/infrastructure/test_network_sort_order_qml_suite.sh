#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/system-monitor/network_sort_order_commit.qml"
HANDLE="$ROOT/components/primitives/DragReorderHandle.qml"
SORT="$ROOT/components/settings/primitives/SettingsSortOrder.qml"
NETWORK="$ROOT/components/settings/sections/SettingsNetworkSection.qml"
HELPER="$ROOT/js/utils/DragReorder.js"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -s "$SUITE" && -s "$HANDLE" && -s "$SORT" && -s "$NETWORK" && -s "$HELPER" ]] || {
    echo 'Network sort-order QML suite or production sources are missing' >&2
    exit 1
}
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 2 ]] || {
    echo 'Network sort-order QML suite must contain exactly two cases' >&2
    exit 1
}
grep -Fq 'Test.finish("network-sort-order-commit", 2)' "$SUITE" || {
    echo 'Network sort-order QML suite result marker is incorrect' >&2
    exit 1
}
qsw_assert_delimiter_balance "$SUITE" 'Network sort-order QML suite delimiters'
qsw_assert_contains "$SORT" 'property var moveHandler: null' 'sort primitive exposes direct commit callback'
qsw_assert_contains "$SORT" 'root.moveHandler(from, to, next.slice(0))' 'sort primitive invokes direct commit callback'
qsw_assert_contains "$NETWORK" 'moveHandler: function(fromIndex, toIndex, nextOrderIds)' 'Network page handles drag indices directly'
qsw_assert_contains "$NETWORK" 'Config.networkUploadFirst = uploadFirst' 'Network commit updates established Config key'
qsw_assert_contains "$HANDLE" 'root.updateDropTarget(root.lastDragSceneX, root.lastDragSceneY)' 'release resolves the final drop target'
qsw_assert_contains "$HELPER" 'function nearestRowDropDestination(sourceIndex, rowGeometries, pointerX, pointerY, horizontalSlop)' 'shared helper resolves compact row targets'

registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_network_sort_order_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
    echo 'Network sort-order QML suite must be registered exactly once' >&2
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
    printf 'SKIP: Network sort-order QML suite not executed: %s\n' "$binary"
fi
printf 'Network sort-order QML suite: two cases registered and guarded: OK\n'
