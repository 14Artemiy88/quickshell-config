#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/system-monitor/network_icon_y_independence.qml"
HELPER="$ROOT/js/networks/NetworkStatIconLayout.js"
WIDGET="$ROOT/components/NetworkStat.qml"
ROW="$ROOT/components/NetworkStatRow.qml"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -s "$SUITE" && -s "$HELPER" && -s "$WIDGET" && -s "$ROW" ]] || {
    echo 'Network icon Y-independence QML suite or production sources are missing' >&2
    exit 1
}
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 3 ]] || {
    echo 'Network icon Y-independence QML suite must contain exactly three cases' >&2
    exit 1
}
grep -Fq 'Test.finish("network-icon-y-independence", 3)' "$SUITE" || {
    echo 'Network icon Y-independence QML suite result marker is incorrect' >&2
    exit 1
}
qsw_assert_delimiter_balance "$SUITE" 'Network icon Y-independence QML suite delimiters'
qsw_assert_delimiter_balance "$HELPER" 'Network icon Y helper delimiters'
qsw_assert_contains "$WIDGET" 'NetworkStatIconLayout.rowHeight(' 'row geometry is computed without icon offsets'
qsw_assert_contains "$WIDGET" 'NetworkStatIconLayout.iconY(' 'icon coordinate uses its own offset'
qsw_assert_not_contains "$WIDGET" 'Math.abs(Config.networkUploadIconOffsetY)' 'Upload icon offset is excluded from row geometry'
qsw_assert_not_contains "$WIDGET" 'Math.abs(Config.networkDownloadIconOffsetY)' 'Download icon offset is excluded from row geometry'
qsw_assert_contains "$WIDGET" 'id: uploadIconText' 'Upload icon is outside the clipped text morph'
qsw_assert_contains "$WIDGET" 'id: downloadIconText' 'Download icon is outside the clipped text morph'
qsw_assert_contains "$ROW" 'NetworkStatIconLayout.rowHeight(' 'text row uses shared base geometry'
qsw_assert_not_contains "$ROW" 'iconOffsetY' 'text row has no ownership of direction icon Y offsets'
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_network_icon_y_independence_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
    echo 'Network icon Y-independence QML suite must be registered exactly once' >&2
    exit 1
}

if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || {
        printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2
        exit 1
    }
    printf 'SKIP: Network icon Y-independence QML suite not executed: %s\n' "$binary"
fi
printf 'Network icon Y-independence QML suite: three cases registered and guarded: OK\n'
