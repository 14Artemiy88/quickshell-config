#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
FILE="$ROOT/components/launcher/Launcher.qml"
qsw_assert_contains "$FILE" 'property int launcherInteractionGeneration: 0' 'interaction generation exists'
qsw_assert_contains "$FILE" 'property int pendingFocusInteractionGeneration: -1' 'pending focus generation exists'
for fn in beginLayoutEdit endLayoutEdit hideLauncher setMode; do
    qsw_assert_section_contains "$FILE" "function $fn(" 'function ' 'launcherInteractionGeneration += 1' "$fn invalidates pending callbacks"
done
qsw_assert_section_contains "$FILE" 'function focusWindow(windowId)' 'function focusCurrentWindow()' 'pendingFocusInteractionGeneration = root.launcherInteractionGeneration' 'focus request captures current generation'
qsw_assert_section_contains "$FILE" 'id: niriFocusProcess' 'Timer {' 'root.launcherOpen && root.mode === root.modeWindows' 'focus completion only affects the active Windows mode'
qsw_assert_section_contains "$FILE" 'id: niriFocusProcess' 'Timer {' 'root.pendingFocusInteractionGeneration === root.launcherInteractionGeneration' 'late callback validates generation'
qsw_assert_section_before "$FILE" 'id: niriFocusProcess' 'Timer {' 'root.pendingFocusInteractionGeneration === root.launcherInteractionGeneration' 'root.hideLauncher()' 'generation guard precedes launcher close'
echo 'Launcher async Niri focus completion cannot close a newer launcher session: OK'
