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
qsw_assert_contains "$PLAYER" 'readonly property bool dashboardMediaActive:' 'dashboard card visibility gate remains explicit'
qsw_assert_contains "$PLAYER" 'id: dashboardPlayersProc' '"--all", "--priority"' 'Dashboard continues discovering alternative backends'
qsw_assert_contains "$PLAYER" 'id: dashboardPlayersProc' 'root.setDashboardPlayers(JSON.parse(this.text))' 'fresh process output updates Dashboard snapshot'
qsw_assert_contains "$PLAYER" 'id: dashboardPlayersProc' 'root.schedulePlayerPolls()' 'Dashboard process completion releases the shared poll scheduler'
qsw_assert_contains "$PLAYER" 'id: proc' 'root.schedulePlayerPolls()' 'primary process completion releases the shared poll scheduler'

qsw_assert_section_contains "$PLAYER" 'function schedulePlayerPolls()' 'readonly property var dashboardPlayer:' 'if (proc.running || dashboardPlayersProc.running' 'scheduler prevents concurrent backend polling'
qsw_assert_section_contains "$PLAYER" 'function schedulePlayerPolls()' 'readonly property var dashboardPlayer:' 'root.playerPollPending && root.dashboardPollPending' 'scheduler detects contended requests'
qsw_assert_section_contains "$PLAYER" 'function schedulePlayerPolls()' 'readonly property var dashboardPlayer:' 'root.dashboardPollFirstWhenContended' 'contended polls alternate to prevent starvation'
qsw_assert_section_contains "$PLAYER" 'Timer {' 'Process {' 'root.playerPollPending = true' 'primary timer queues a poll request'
qsw_assert_section_contains "$PLAYER" 'Timer {' 'onDashboardMediaActiveChanged:' 'root.dashboardPollPending = true' 'Dashboard timer queues a poll request'
qsw_assert_section_not_contains "$PLAYER" 'Timer {' 'Process {' 'proc.running = true' 'primary timer does not bypass the shared scheduler'
qsw_assert_section_not_contains "$PLAYER" 'Timer {' 'onDashboardMediaActiveChanged:' 'dashboardPlayersProc.running = true' 'Dashboard timer does not bypass the shared scheduler'

qsw_assert_contains "$PLAYER" 'Settings.loaded && Settings.player && root.dashboardMediaActive' 'Dashboard poller stays gated by loaded/player/card state'
qsw_assert_section_contains "$PLAYER" 'onDashboardMediaActiveChanged:' 'Connections {' 'dashboardPlayersProc.running = false' 'hiding Media cancels an active Dashboard scan'
qsw_assert_section_contains "$PLAYER" 'function onPlayerChanged()' 'function onLoadedChanged()' 'dashboardPlayersProc.running = false' 'disabling Player cancels both poll processes'
qsw_assert_contains "$DEFAULTS" 'dashboardVisibleCards: ["today", "system", "network", "weather", "media"]' 'default Dashboard layout keeps Media enabled'
qsw_assert_contains "$SHELL" 'dashboardActive: Settings.dashboard && shell.dashboardVisible' 'Dashboard lifecycle signal remains connected to Player'

# Keep the primary backend scan at the configured cadence while a backend is
# active, but back off empty scans to at most one every 2 seconds.
qsw_assert_contains "$PLAYER" 'readonly property int effectivePlayerPollInterval' 'adaptive primary poll interval missing'
qsw_assert_contains "$PLAYER" 'var hasActiveBackend = root.player && String(root.player.player || "").trim().length > 0' 'idle detection must retain paused/playing backend snapshots'
qsw_assert_contains "$PLAYER" 'Math.max(configured, Math.min(2000, configured * 2))' 'idle polling must be capped at 2 seconds'
qsw_assert_contains "$PLAYER" 'interval: root.effectivePlayerPollInterval' 'primary poll timer does not use adaptive cadence'

echo 'PASS: Player and Dashboard backend polls are serialized, fair, visibility-gated, and adaptive while idle'
