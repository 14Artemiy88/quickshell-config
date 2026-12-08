#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

CARDS="$ROOT/js/dashboard/DashboardCards.js"
SUITE="$ROOT/tests/qml/dashboard/layout_geometry.qml"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
CHECK="$ROOT/CHECK.sh"

qsw_assert_contains "$CARDS" 'source.length >= 3 && source.length % 2 === 1' 'wide lead is used only when peer cards split evenly'
qsw_assert_contains "$CARDS" 'four cards return to two balanced' 'layout resolver documents the four-card reset'
qsw_assert_contains "$SUITE" 'Dashboard lead span adapts when the visible card count changes' 'QML suite covers live card-count adaptation'
qsw_assert_contains "$SUITE" 'fiveCardLayout.kind, "wide-lead-horizontal"' 'five-card selection retains the Bento lead'
qsw_assert_contains "$SUITE" 'fourCardLayout.kind, "balanced"' 'four-card selection removes the Bento lead'
qsw_assert_contains "$SUITE" 'restoredLayout.kind, "wide-lead-horizontal"' 'restoring the fifth card restores the Bento lead'
qsw_assert_contains "$SUITE" 'Dashboard lead span adapts when the visible card count changes' 'card-count test is part of the QML suite'
qsw_assert_delimiter_balance "$SUITE" 'Dashboard layout geometry QML suite delimiters'
qsw_assert_delimiter_balance "$CARDS" 'Dashboard card layout JavaScript delimiters'
qsw_assert_contains "$CHECK" 'run_test "$ROOT/tests/dashboard/test_dashboard_lead_span_adaptation.sh"' 'lead-span adaptation test is registered in CHECK'

if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || {
        printf 'Unexpected Quickshell runtime resolution failure (%s): %s\n' "$status" "$binary" >&2
        exit "$status"
    }
    printf 'SKIP: Dashboard layout geometry QML suite not executed: %s\n' "$binary"
fi
printf 'Dashboard lead span adaptation contract: PASS\n'
