#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
FILE="$ROOT/components/hotkeys/HotkeyManager.qml"
for token in 'id: kdeSignalMonitorSyncQueueTimer' 'kdeSignalMonitorSyncQueueTimer.start()' 'kdeSignalMonitorSyncScheduled = false' '!root.kdeSignalMonitorStopping' 'root.syncKdeGlobalBindings()'; do qsw_assert_contains "$FILE" "$token"; done
qsw_assert_not_contains "$FILE" 'Qt.callLater(' 'manager has no uncancellable deferred sync closure'
qsw_assert_section_contains "$FILE" 'Component.onDestruction:' $'\n    Shortcut {' 'kdeSignalMonitorStopping = true' 'shutdown flag is set before teardown'
for timer in kdeSignalMonitorSyncQueueTimer kdeRecoveryTimer kdeSyncTimeout kdeSignalMonitorRecoveryTimer kdeSignalMonitorStartupTimer kdeSignalMonitorHealthyTimer kdeSignalLegacySuppressionTimer; do
 qsw_assert_section_contains "$FILE" 'Component.onDestruction:' $'\n    Shortcut {' "$timer.stop()" "$timer is stopped during teardown"
done
for token in $'if (kdeSyncProcess.running)\n            kdeSyncProcess.running = false' $'if (kdeSignalMonitor.running)\n            kdeSignalMonitor.running = false'; do qsw_assert_section_contains "$FILE" 'Component.onDestruction:' $'\n    Shortcut {' "$token" 'in-flight helper process terminated during teardown'; done
printf 'KDE hotkey deferred work and process/timer teardown: PASS\n'
