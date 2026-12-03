#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
FILE="$ROOT/components/hotkeys/HotkeyManager.qml"
qsw_assert_contains "$FILE" 'property bool kdeSignalMonitorRecoveryScheduled: false'
for token in '|| kdeSignalMonitorRecoveryScheduled' '|| kdeSignalMonitor.running' 'kdeSignalMonitorRecoveryScheduled = true' 'kdeSignalMonitorRecoveryTimer.restart()'; do qsw_assert_section_contains "$FILE" 'function scheduleKdeSignalMonitorRecovery()' $'\n    function ' "$token" 'single-flight recovery scheduling'; done
for token in 'root.kdeSignalMonitorRecoveryScheduled = false' $'if (!root.kdeSession || root.kdeSignalMonitorStopping || kdeSignalMonitor.running)\n                return'; do qsw_assert_section_contains "$FILE" 'id: kdeSignalMonitorRecoveryTimer' $'\n    Timer {' "$token" 'recovery timer rechecks state'; done
for token in 'kdeSignalMonitorRecoveryTimer.stop()' 'root.kdeSignalMonitorRecoveryScheduled = false'; do qsw_assert_section_contains "$FILE" 'id: kdeSignalMonitor' $'\n    Connections {' "$token" 'successful start cancels queued recovery'; done
qsw_assert_contains "$FILE" $'kdeSignalMonitorRecoveryScheduled = false\n        kdeSignalMonitorStartupTimer.stop()' 'teardown clears recovery guard'
printf 'KDE signal monitor recovery single-flight and race handling: PASS\n'
