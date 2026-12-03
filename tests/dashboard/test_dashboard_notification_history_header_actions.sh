#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/Dashboard.qml"; CLUSTER_START='id: dashboardHeaderActions'; CLUSTER_END='component UsageMeter'
for fragment in 'anchors.top: drawer.top' 'anchors.right: drawer.right' 'anchors.topMargin: 18' 'anchors.rightMargin: 18' 'width: implicitWidth' 'height: 36' 'spacing: 4' 'id: settingsButton' 'id: historyBackButton' 'id: closeButton'; do qsw_assert_section_contains "$QML" "$CLUSTER_START" "$CLUSTER_END" "$fragment" 'shared Dashboard header actions'; done
qsw_assert_section_before "$QML" "$CLUSTER_START" "$CLUSTER_END" 'id: settingsButton' 'id: historyBackButton'
qsw_assert_section_before "$QML" "$CLUSTER_START" "$CLUSTER_END" 'id: historyBackButton' 'id: closeButton'
qsw_assert_not_contains "$QML" 'id: historySettingsButton'; qsw_assert_not_contains "$QML" 'id: historyCloseButton'
for page in mainDashboardContent dashboardHistoryContent; do qsw_assert_section_contains "$QML" "id: $page" 'id: dashboardHeaderActions' 'Layout.rightMargin: dashboardHeaderActions.implicitWidth + 10' "$page reserves room for corner actions"; done
qsw_assert_section_contains "$QML" 'id: settingsButton' 'id: historyBackButton' 'Layout.preferredWidth: 36'
qsw_assert_section_contains "$QML" 'id: settingsButton' 'id: historyBackButton' 'Layout.preferredHeight: 36'
qsw_assert_section_contains "$QML" 'id: settingsButton' 'id: historyBackButton' 'root.closeRequested()'
qsw_assert_section_contains "$QML" 'id: settingsButton' 'id: historyBackButton' 'root.settingsRequested()'
qsw_assert_section_contains "$QML" 'id: historyBackButton' 'id: closeButton' 'visible: root.historyViewActive || animatedSlotWidth > 0.5'
qsw_assert_section_contains "$QML" 'id: historyBackButton' 'id: closeButton' 'root.historyViewActive = false'
qsw_assert_section_contains "$QML" 'id: historyBackButton' 'id: closeButton' 'historyGroupDeleteConfirmationPending = ""'
qsw_assert_section_contains "$QML" 'id: closeButton' 'component UsageMeter' 'text: "×"'
qsw_assert_section_count "$QML" "$CLUSTER_START" "$CLUSTER_END" 'id: closeButton' 1
printf 'Dashboard shared corner Settings/Back/Close cluster and reserved header layout: PASS\n'
