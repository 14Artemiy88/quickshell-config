#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
TAB="$ROOT/components/settings/primitives/SettingsTabBase.qml"
PAGE_HOST="$ROOT/components/settings/SettingsPageHost.qml"
NAV="$ROOT/components/settings/SettingsNavigation.qml"
CONTROLLER="$ROOT/components/settings/SettingsNavigationController.qml"
qsw_assert_contains "$TAB" 'property bool persistentSelectionHighlight: false' 'persistent selection is opt-in'
qsw_assert_contains "$TAB" 'readonly property bool persistentSelectionActive: root.persistentSelectionHighlight && root.selected' 'persistent selection depends on selected state, not focus'
qsw_assert_contains "$TAB" 'root.persistentSelectionActive ? root.persistentSelectedBackground' 'persistent selected treatment uses selected state'
qsw_assert_contains "$TAB" $'root.persistentSelectionActive\n                        ? root.persistentSelectedBorderColor' 'persistent border uses selected state'
qsw_assert_contains "$TAB" 'root.selected ? root.effectiveSelectedTextColor : root.normalTextColor' 'selected label stays highlighted after focus moves'
qsw_assert_contains "$PAGE_HOST" 'persistentSelectionHighlight: true' 'horizontal subtabs opt into persistent selection'
qsw_assert_contains "$PAGE_HOST" 'selected: root.host && root.host.currentPageSubTabIndex === index' 'active subtab remains keyed to selected content'
qsw_assert_contains "$NAV" 'persistentSelectionHighlight: true' 'sidebar page keeps persistent highlight'
qsw_assert_count "$NAV" 'persistentSelectionHighlight: true' 2 'standalone and nested sidebar pages preserve selected state'
qsw_assert_contains "$CONTROLLER" 'root.currentPageSubTabIndex = 0' 'changing page resets subtab index'
echo 'Horizontal subtab selected appearance persists independently from sidebar focus: OK'
