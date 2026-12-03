#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
PLAYER="$ROOT/components/Player.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
SHELL="$ROOT/shell.qml"
qsw_assert_section_contains "$PLAYER" 'readonly property bool dashboardMediaActive:' 'property var dashboardPlayers:' 'root.dashboardActive' 'Dashboard media polling begins from Dashboard lifecycle'
qsw_assert_section_contains "$PLAYER" 'readonly property bool dashboardMediaActive:' 'property var dashboardPlayers:' 'Array.isArray(Config.dashboardVisibleCards)' 'media visibility list is validated'
qsw_assert_section_contains "$PLAYER" 'readonly property bool dashboardMediaActive:' 'property var dashboardPlayers:' 'Config.dashboardVisibleCards.indexOf("media") >= 0' 'polling depends on visible media card'
qsw_assert_contains "$PLAYER" 'running: Settings.loaded && Settings.player && root.dashboardMediaActive' 'secondary Player timer stops when media card is hidden'
qsw_assert_contains "$PLAYER" 'onTriggered: if (Settings.player && root.dashboardMediaActive && !dashboardPlayersProc.running)' 'timer callback uses same media-card gate'
qsw_assert_section_contains "$PLAYER" 'id: dashboardPlayersProc' 'Timer {' 'if (root.dashboardMediaActive && Settings.player)' 'stale process output is guarded'
qsw_assert_section_contains "$PLAYER" 'id: dashboardPlayersProc' 'Timer {' 'root.setDashboardPlayers(JSON.parse(this.text))' 'fresh process output updates Dashboard snapshot'
qsw_assert_section_contains "$PLAYER" 'onDashboardMediaActiveChanged:' 'Connections {' 'if (!root.dashboardMediaActive)' 'closing Dashboard/hiding Media clears snapshots'
qsw_assert_contains "$PLAYER" 'Settings.loaded && Settings.player && root.dashboardMediaActive && !dashboardPlayersProc.running' 'load/player handlers do not restart hidden-card poller'
qsw_assert_contains "$DEFAULTS" 'dashboardVisibleCards: ["today", "system", "network", "weather", "media"]' 'default Dashboard layout keeps Media enabled'
qsw_assert_contains "$SHELL" 'dashboardActive: Settings.dashboard && shell.dashboardVisible' 'Dashboard lifecycle signal remains connected to Player'
echo 'PASS: Dashboard all-player polling is gated by actual Media card visibility'
