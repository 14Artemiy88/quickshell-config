#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
FILE="$ROOT/components/hotkeys/HotkeyManager.qml"
for timer in kdeSignalLegacySuppressionTimer kdeSignalMonitorStartupTimer; do
 qsw_assert_contains "$FILE" "id: $timer" "$timer remains locally declared"
 qsw_assert_not_contains "$FILE" "root.$timer" "$timer is never accessed as a root property"
done
for token in 'kdeSignalLegacySuppressionTimer.stop()' 'kdeSignalMonitorStartupTimer.restart()' 'kdeSignalMonitorStartupTimer.stop()'; do qsw_assert_contains "$FILE" "$token"; done
printf 'KDE hotkey local Timer id references: PASS\n'
