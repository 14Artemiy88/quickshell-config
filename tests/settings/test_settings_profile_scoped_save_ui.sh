#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
WIDGET="$ROOT/components/settings/SettingsWidget.qml"
CONTROLLER="$ROOT/components/settings/SettingsProfileController.qml"
MODULES="$ROOT/components/settings/sections/SettingsModulesSection.qml"
HOST="$ROOT/components/settings/SettingsPageHost.qml"
HEADING="$ROOT/components/settings/primitives/SettingsPageHeading.qml"
COLORS="$ROOT/components/settings/sections/SettingsColorsSection.qml"
BAR="$ROOT/components/settings/sections/SettingsBarSection.qml"
REGISTRY="$ROOT/js/settings/SettingsPageRegistry.js"
SETTINGS="$ROOT/Settings.qml"
PROFILES="$ROOT/js/settings/SettingsProfiles.js"

qsw_assert_contains "$SETTINGS" 'function saveProfileScope(name, scope, argument)' 'Settings scoped-save adapter'
qsw_assert_contains "$SETTINGS" 'return SettingsProfiles.saveProfileScope(root, name, scope, argument)' 'Settings delegates scoped save to profile backend'
qsw_assert_contains "$PROFILES" 'function saveProfileScope(owner, name, scope, argument)' 'profile backend scoped-save implementation'
qsw_assert_contains "$PROFILES" 'if (!selectedPaths.length) return false' 'scoped save never falls back to saving everything'
qsw_assert_contains "$WIDGET" 'readonly property bool quickSavePageAvailable:' 'page-scoped save availability'
qsw_assert_contains "$WIDGET" 'property alias profileController: settingsProfileController' 'profile controller exposure'
for token in \
    'function canSaveScope(scope, argument)' \
    'function saveScope(scope, argument)' \
    'function saveAll()' \
    'function loadProfile(name)' \
    'function deleteProfile(name)'; do
    qsw_assert_contains "$CONTROLLER" "$token" "profile controller method: $token"
done
qsw_assert_contains "$HEADING" 'root.host.profileController.saveScope(root.resolvedSaveScope)' 'page heading saves only the resolved scope'
qsw_assert_contains "$HEADING" 'Сохранить всё в активный профиль' 'explicit save-all label'
qsw_assert_not_contains "$WIDGET" 'text: "Всё"' 'no duplicate save-all text in widget'
qsw_assert_contains "$HOST" 'SettingsPageHeading {' 'page host uses shared heading'
qsw_assert_contains "$HEADING" 'SettingsSaveButton {' 'shared heading uses save primitive'
qsw_assert_contains "$HEADING" 'iconText: "󰆔"' 'shared save icon'
qsw_assert_contains "$HEADING" 'Сохранить изменения этого раздела в активный профиль' 'scoped save tooltip'
qsw_assert_contains "$MODULES" 'saveScope: "modules"' 'Modules page has its own save scope'
qsw_assert_contains "$REGISTRY" '{ id: "bar", saveScope: "bar", subTabs: ["Общие", "Приложения", "Раскладка", "Обновления", "Gmail", "Лоток"] }' 'Bar page owns its page-level Save/Reset scope'
qsw_assert_contains "$BAR" 'changeKeys: ({ nested: { barSettings: ["showMinimized", "currentDesktopOnly", "applicationIconSize", "groupApplications", "showWindowCount", "showActiveIndicator"] } })' 'the application-list frame tracks only its own nested Bar keys'
qsw_assert_contains "$REGISTRY" '{ id: "bar", saveScope: "bar", subTabs: ["Общие", "Приложения", "Раскладка", "Обновления", "Gmail", "Лоток"] }' 'Bar is registered as a standalone scoped page'
qsw_assert_contains "$MODULES" 'host.profileController.saveScope("moduleRow", moduleRow.moduleName)' 'module row saves its own scope'
qsw_assert_contains "$MODULES" 'host.profileController.saveScope("moduleRow", "launcher")' 'Launcher module row saves Launcher scope'
qsw_assert_contains "$COLORS" 'saveScope: "themes"' 'Themes page save scope'
qsw_assert_not_contains "$COLORS" 'text: "Всё"' 'no duplicate save-all text in Colors page'
qsw_assert_contains "$COLORS" 'SettingsPageHeading {' 'Colors page uses shared heading'
qsw_assert_contains "$COLORS" 'host.profileController.saveScope("colors", modelData.colors)' 'color group saves its own scope'
qsw_assert_contains "$PROFILES" 'function profileSavePathMatches(owner, scope, argument, path)' 'scope-path matcher retained'
qsw_assert_contains "$PROFILES" 'function hasSaveChanges(owner, scope, argument)' 'Save visibility uses the same scope matcher as persistence'
qsw_assert_contains "$SETTINGS" 'function hasSaveChanges(scope, argument)' 'Settings exposes the scoped Save-visibility adapter'
qsw_assert_contains "$SETTINGS" 'readonly property var resetOverridePaths: SettingsProfiles.changedPathsFromDelta(resetOverrides)' 'Save visibility consumes a cached path index'
qsw_assert_contains "$CONTROLLER" 'settings.hasSaveChanges(key, argument)' 'Save controller checks persisted scope paths'

echo 'Scoped profile save controls and scope-aware visibility wiring: OK'
