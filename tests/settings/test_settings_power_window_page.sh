#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SECTION="$ROOT/components/settings/sections/SettingsPowerWindowSection.qml"
REGISTRY="$ROOT/js/settings/SettingsPageRegistry.js"
SCOPE="$ROOT/js/settings/SettingsScopeRegistry.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
NAV="$ROOT/components/settings/SettingsNavigationController.qml"
CONTENT="$ROOT/components/settings/SettingsPageContent.qml"
qsw_assert_contains "$REGISTRY" '{ id: "powerWindow", defaultLabel: "Окно питания", groupId: "general"' 'Power Window has a separate sidebar tab'
qsw_assert_contains "$REGISTRY" '{ id: "powerWindow", saveScope: "powerWindow", subTabs: [] }' 'Power Window has a dedicated profile scope and no unnecessary subtabs'
qsw_assert_contains "$SECTION" 'visible: host && host.currentPageId === "powerWindow"' 'Power Window settings render only on the new page'
qsw_assert_contains "$SECTION" 'heading: "Кнопки окна питания"' 'Action visibility and ordering group is present'
qsw_assert_contains "$SECTION" 'function setPowerActionEnabled(actionId, enabled)' 'Action visibility is editable'
qsw_assert_contains "$SECTION" 'function setPowerActionOrder(nextOrder)' 'Action ordering is editable'
qsw_assert_contains "$SCOPE" 'if (scope === "powerWindow") return startsWithAny(root, ["powerWindow", "animationPowerWindowVisibility"])' 'Power Window actions and window animation belong to its page scope'
qsw_assert_contains "$SECTION" 'heading: "Появление и исчезновение окна"' 'The Power Window page exposes whole-window visibility animation controls'
qsw_assert_contains "$SECTION" 'animationPowerWindowVisibilityStyle' 'Window direction is independently configurable'
qsw_assert_contains "$SECTION" 'animationPowerWindowVisibilityDuration' 'Window duration is configurable' 
qsw_assert_contains "$RESETS" 'function resetPowerWindowSettingsImplementation(owner, config)' 'Power Window Reset restores both preference keys'
qsw_assert_contains "$NAV" 'case "powerWindow": settings.resetPowerWindowSettings(); break' 'Page reset dispatches to the Power Window scope'
qsw_assert_contains "$CONTENT" 'SettingsPowerWindowSection {' 'Power Window page is mounted in the page host'
echo 'Power Window standalone page, profile scope, Save/Reset and controls: PASS'
