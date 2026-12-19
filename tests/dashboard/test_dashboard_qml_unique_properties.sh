#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/Dashboard.qml"
qsw_assert_regex_count "$QML" '^[[:space:]]*screen[[:space:]]*:' 1 'Dashboard PanelWindow defines screen exactly once'
qsw_assert_regex_count "$QML" '^[[:space:]]*function[[:space:]]+resolveDashboardScreen[[:space:]]*\(' 1 'Dashboard has one monitor resolver'
qsw_assert_contains "$QML" 'readonly property string configuredMonitorName: String((Settings.moduleMonitors || {}).dashboard || Config.monitorName || "")' 'Dashboard honors per-module monitor selection'
qsw_assert_contains "$QML" 'readonly property var dashboardTargetScreen: ScreenTopology.surfacesReady' 'Dashboard keeps a screen-topology readiness gate'
qsw_assert_contains "$QML" 'screen: root.dashboardTargetScreen' 'Dashboard PanelWindow uses its resolved target screen'
qsw_assert_contains "$QML" 'return ScreenTopology.resolveScreen(root.configuredMonitorName, Config.monitorName)' 'Dashboard resolves its configured monitor through ScreenTopology'
printf 'Dashboard QML unique screen property and monitor resolver: OK\n'
