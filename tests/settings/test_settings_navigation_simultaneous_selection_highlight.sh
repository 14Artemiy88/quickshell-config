#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
NAV="$ROOT/components/settings/SettingsNavigation.qml"
PAGE_HOST="$ROOT/components/settings/SettingsPageHost.qml"
BASE="$ROOT/components/settings/primitives/SettingsTabBase.qml"
CONTROLLER="$ROOT/components/settings/SettingsNavigationController.qml"
qsw_assert_count "$NAV" 'persistentSelectionHighlight: true' 2 'both standalone and nested sidebar rows preserve selected state'
qsw_assert_contains "$NAV" 'selected: visible && root.host.isSettingsTabSelected(modelData.items[0].id)' 'standalone sidebar selection follows current page'
qsw_assert_contains "$NAV" 'selected: root.host.isSettingsTabSelected(parent.modelData.id)' 'nested sidebar selection follows current page'
qsw_assert_contains "$PAGE_HOST" 'persistentSelectionHighlight: true' 'horizontal subtab preserves selected state'
qsw_assert_contains "$PAGE_HOST" 'selected: root.host && root.host.currentPageSubTabIndex === index' 'horizontal selected state follows chosen content index'
qsw_assert_contains "$BASE" 'readonly property bool persistentSelectionActive: root.persistentSelectionHighlight && root.selected' 'persistent selection is independent from keyboard focus'
qsw_assert_contains "$BASE" 'property color persistentSelectedBackground: "transparent"' 'frame and text styles retain transparent fallback fill'
qsw_assert_contains "$BASE" 'root.persistentSelectionBackgroundColor' 'background style uses the selected ARGB active-item color'
qsw_assert_contains "$BASE" 'Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.18)' 'theme-following background preserves its subtle default alpha'
qsw_assert_contains "$BASE" 'root.persistentSelectionStyle === "border" || root.persistentSelectionStyle === "border_text"' 'frame styles retain the active-item border'
qsw_assert_contains "$BASE" 'root.selected ? root.effectiveSelectedTextColor : root.normalTextColor' 'selected label retains selected text color'
qsw_assert_contains "$CONTROLLER" 'function isSettingsTabSelected(id)' 'controller exposes page-selected lookup'
qsw_assert_contains "$CONTROLLER" 'root.currentPageId === String(id)' 'sidebar state is independent from subtab index and focus'
echo 'Sidebar page and horizontal subtab can remain highlighted simultaneously: OK'
