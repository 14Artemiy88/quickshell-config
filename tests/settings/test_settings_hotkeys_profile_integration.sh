#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
REGISTRY="$ROOT/js/settings/SettingsPageRegistry.js"; CONFIG="$ROOT/Config.qml"; DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"; APPLY="$ROOT/js/settings/SettingsApplyCore.js"; PERSISTENCE="$ROOT/js/settings/SettingsPersistence.js"; PROFILES="$ROOT/js/settings/SettingsProfiles.js"; RESETS="$ROOT/js/settings/SettingsResets.js"; SETTINGS="$ROOT/Settings.qml"; NAV="$ROOT/components/settings/SettingsNavigationController.qml"; DIRTY="$ROOT/js/settings/SettingsDirtyState.js"; SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"; CONTENT="$ROOT/components/settings/SettingsPageContent.qml"; SECTION="$ROOT/components/settings/sections/SettingsHotkeysSection.qml"; ROWS="$ROOT/components/settings/sections/HotkeyActionRows.qml"; HEADING="$ROOT/components/settings/primitives/SettingsPageHeading.qml"
qsw_assert_contains "$REGISTRY" '{ id: "hotkeys", defaultLabel: "Горячие клавиши", groupId: "general"' 'Hotkeys settings page registry'
qsw_assert_contains "$REGISTRY" '{ id: "hotkeys", saveScope: "hotkeys", subTabs: ["Лаунчер", "Окно настроек", "Dashboard"] }' 'Hotkeys feature subtabs'
for file in "$CONFIG" "$DEFAULTS"; do qsw_assert_contains "$file" 'hotkeyBindings: ({})' 'Hotkey bindings object default'; qsw_assert_contains "$file" 'general: ["general", "hotkeys"]' 'Hotkeys settings group membership'; done
qsw_assert_contains "$APPLY" 'Config.hotkeyBindings = o.hotkeyBindings && typeof o.hotkeyBindings === "object"' 'Profile applies object-valued bindings'
qsw_assert_contains "$APPLY" '!Array.isArray(o.hotkeyBindings)' 'Profile rejects array-valued bindings'
qsw_assert_contains "$PERSISTENCE" 'hotkeyBindings: cloneValue(config.hotkeyBindings || {})' 'Profile persistence clones hotkey bindings'
qsw_assert_contains "$PROFILES" 'if (scope === "hotkeys") return root === "hotkeyBindings"' 'Hotkeys sparse profile scope'
qsw_assert_contains "$RESETS" 'function resetHotkeysSettings(owner, config)' 'Hotkeys reset implementation'
qsw_assert_contains "$SETTINGS" 'function resetHotkeysSettings() { SettingsResets.resetHotkeysSettings(root, Config) }' 'Settings reset wrapper'
qsw_assert_contains "$DIRTY" 'hotkeys: "hotkeys"' 'Hotkeys page-level profile scope'
qsw_assert_contains "$NAV" 'case "hotkeys": settings.resetHotkeysSettings(); break' 'Hotkeys reset routing'
qsw_assert_contains "$CONTENT" 'objectName: "settings-search-page:hotkeys"' 'Hotkeys page object name'
qsw_assert_contains "$CONTENT" 'SettingsHotkeysSection {' 'Hotkeys page content component'
qsw_assert_regex_count "$SECTION" 'settingsSearchSubTabIndex: [0-2]' 9 'Hotkeys feature subtab search indexes'
qsw_assert_count "$SECTION" 'showFrame: true' 9 'Hotkeys feature subtab frames'
qsw_assert_contains "$SCOPES" '"hotkeys": [' 'Hotkeys subtab dirty selectors'
qsw_assert_contains "$NAV" 'return SettingsSubTabScopes.changeSpec(pageId, sub)' 'Navigation controller delegates subtab scope lookup'
qsw_assert_contains "$SECTION" 'HotkeyActionRows {' 'Shared hotkey action rows component'
test -f "$ROWS"
qsw_assert_contains "$SCOPES" '{ nested: { hotkeyBindings: ["shell.toggleLauncher", "launcher.tab.1"' 'Launcher dirty action selector'
qsw_assert_contains "$SCOPES" '{ nested: { hotkeyBindings: ["shell.openSettings", "settings.exitMoveMode"' 'Settings dirty action selector'
qsw_assert_contains "$SCOPES" '{ nested: { hotkeyBindings: ["shell.openDashboard", "dashboard.openNotificationHistory", "dashboard.backOrClose", "dashboard.toggleCardEditMode", "shell.toggleDnd"] } }' 'Dashboard dirty action selector'
qsw_assert_contains "$SECTION" 'root.settings.save()' 'Hotkey edits persist sparse overrides'
qsw_assert_contains "$SECTION" 'function hasOverride(actionId)' 'Per-row override detection'
qsw_assert_contains "$ROWS" 'visible: root.controller && root.controller.hasOverride(modelData.id)' 'Per-row reset visibility'
qsw_assert_contains "$HEADING" 'profileController.saveScope(root.resolvedSaveScope)' 'Hotkey heading saves resolved scope'
qsw_assert_contains "$CONFIG" 'hotkeys: "Горячие клавиши"' 'Hotkeys scope label'
echo 'hotkey Settings page, persistence, sparse profile scope and Reset integration: PASS'
