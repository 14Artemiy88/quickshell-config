#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
UI="$ROOT/components/TopApps.qml"
source "$ROOT/tests/lib/assertions.sh"
qsw_assert_before "$UI" 'id: usageBar' 'x: root.layoutRowWidth - width' 'bar is painted before text values'
qsw_assert_section_contains "$UI" 'Primitives.ModuleFrame {' 'Column {' 'clip: false' 'transparent bar canvas stays unclipped'
qsw_assert_contains "$UI" 'visible: Config.topAppsShowBars && root.effectiveBarWidth > 0' 'bar is hidden instead of overlapping value column'
echo 'Top Apps bar overlay and stable value placement: OK'
