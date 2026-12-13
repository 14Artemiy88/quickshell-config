#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

DASHBOARD="$ROOT/components/Dashboard.qml"
MANAGER="$ROOT/components/hotkeys/HotkeyManager.qml"
SHELL_QML="$ROOT/shell.qml"
SUITE="$ROOT/tests/qml/dashboard/notification_history_hotkeys.qml"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
CHECK="$ROOT/CHECK.sh"

qsw_assert_contains "$DASHBOARD" 'sequence: root.backOrCloseSequence' 'Dashboard owns the Escape shortcut sequence'
qsw_assert_contains "$DASHBOARD" 'context: Qt.WindowShortcut' 'Escape is scoped to the focused Dashboard window'
qsw_assert_contains "$DASHBOARD" 'enabled: root.open && root.backOrCloseShortcutEnabled' 'Escape is enabled only while Dashboard owns the active surface'
qsw_assert_contains "$SHELL_QML" 'backOrCloseSequence: hotkeyManager.sequenceFor("dashboard.backOrClose")' 'configured binding reaches Dashboard'
qsw_assert_contains "$SHELL_QML" 'backOrCloseShortcutEnabled: hotkeyManager.inDashboardContext()' 'Dashboard shortcut follows centralized context rules'
qsw_assert_contains "$SHELL_QML" 'onBackOrCloseRequested: hotkeyManager.activate("dashboard.backOrClose")' 'Dashboard delegates history/close behavior to the manager'
qsw_assert_not_contains "$MANAGER" 'sequence: root.sequenceFor("dashboard.backOrClose")' 'the shell ApplicationShortcut cannot double-fire Dashboard Escape'
qsw_assert_contains "$MANAGER" 'case "dashboard.backOrClose":' 'the action dispatcher remains centralized'
qsw_assert_contains "$SUITE" 'focused child controls cannot starve it' 'QML suite covers focused-child shortcut ownership'
qsw_assert_delimiter_balance "$DASHBOARD" 'Dashboard QML delimiters'
qsw_assert_delimiter_balance "$SUITE" 'Dashboard hotkey QML suite delimiters'
qsw_assert_contains "$CHECK" 'run_test "$ROOT/tests/dashboard/test_dashboard_escape_window_shortcut.sh"' 'Dashboard Escape window shortcut test is registered'

if binary="$($RUNNER --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected Quickshell runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit "$status"; }
    printf 'SKIP: Dashboard hotkey QML suite not executed: %s\n' "$binary"
fi
printf 'Dashboard Escape window-scoped shortcut contract: PASS\n'
