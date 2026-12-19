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
qsw_assert_contains "$SECTION" 'heading: "Фон рабочего стола"' 'Screen-backdrop settings have a separate group'
qsw_assert_contains "$SECTION" 'powerWindowBackdropEnabled' 'Screen-backdrop toggle is wired to its own profile setting'
qsw_assert_contains "$SECTION" 'heading: "Кнопки окна питания"' 'Action visibility and ordering group is present'
qsw_assert_contains "$SECTION" 'function setPowerActionEnabled(actionId, enabled)' 'Action visibility is editable'
qsw_assert_contains "$SECTION" 'function setPowerActionOrder(nextOrder)' 'Action ordering is editable'
qsw_assert_contains "$SCOPE" 'if (scope === "powerWindow") return startsWithAny(root, ["powerWindow", "animationPowerWindowVisibility"])' 'Power Window actions and window animation belong to its page scope'
qsw_assert_contains "$SECTION" 'heading: "Появление и исчезновение окна"' 'The Power Window page exposes whole-window visibility animation controls'
qsw_assert_contains "$SECTION" 'animationPowerWindowVisibilityStyle' 'Window direction is independently configurable'
qsw_assert_contains "$SECTION" 'animationPowerWindowVisibilityDuration' 'Window duration is configurable' 
qsw_assert_contains "$RESETS" 'function resetPowerWindowSettingsImplementation(owner, config)' 'Power Window Reset restores page preferences'
qsw_assert_contains "$RESETS" 'config.powerWindowBackdropEnabled = profile.powerWindowBackdropEnabled === undefined' 'Page Reset restores the backdrop toggle'
qsw_assert_contains "$ROOT/js/settings/SettingsPersistence.js" 'powerWindowBackdropEnabled: config.powerWindowBackdropEnabled !== false' 'The backdrop preference is persisted in profiles'
qsw_assert_contains "$ROOT/js/settings/SettingsApplyCore.js" 'Config.powerWindowBackdropEnabled = o.powerWindowBackdropEnabled !== false' 'Legacy profile loading defaults the backdrop to enabled'
qsw_assert_contains "$ROOT/components/PowerWindow.qml" 'visible: Config.powerWindowBackdropEnabled !== false' 'Runtime backdrop visibility follows the dedicated toggle'
qsw_assert_contains "$ROOT/components/PowerWindow.qml" 'color: Settings.moduleBackgrounds.powerWindow !== false ? Config.settingsBackground : Config.transparent' 'The panel card background remains controlled independently'
qsw_assert_contains "$NAV" 'case "powerWindow": settings.resetPowerWindowSettings(); break' 'Page reset dispatches to the Power Window scope'
qsw_assert_contains "$CONTENT" 'SettingsPowerWindowSection {' 'Power Window page is mounted in the page host'
echo 'Power Window standalone page, profile scope, Save/Reset and controls: PASS'
