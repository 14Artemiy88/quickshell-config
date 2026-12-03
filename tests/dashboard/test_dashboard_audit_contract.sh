#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/Dashboard.qml"; CARDS="$ROOT/js/dashboard/DashboardCards.js"; SHELL="$ROOT/shell.qml"
for fragment in 'readonly property real targetWidth:' 'parent.width / root.drawerUiScale - 32' 'readonly property real visualWidth: width * root.drawerUiScale' 'readonly property real targetX:' 'parent.width - visualWidth - 16' 'anchors.margins: 18' 'function moveKeyboardFocus(' 'function moveKeyboardPage(' 'function moveKeyboardToEdge(' 'Keys.onPressed: function(event)' 'id: compactMediaSeekMouseArea' 'id: wideMediaSeekMouseArea' 'root.seekDashboardMediaAtPointer(' 'Accessible.role: Accessible.Grouping'; do qsw_assert_contains "$QML" "$fragment"; done
qsw_assert_contains "$CARDS" 'function resolveDashboardLayout('
qsw_assert_contains "$CARDS" 'function drawerWidthForScreenWidth('
qsw_assert_contains "$SHELL" 'onSettingsRequested: shell.settingsVisible = true'
qsw_assert_not_contains "$QML" 'signal moduleSettingsRequested'
printf 'Dashboard audit contract: PASS\n'
