#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
MODULES="$ROOT/components/settings/sections/SettingsModulesSection.qml"
LAUNCHER="$ROOT/components/settings/sections/SettingsLauncherSection.qml"
WIDGET="$ROOT/components/settings/SettingsWidget.qml"
META="$ROOT/js/settings/SettingsMetadata.js"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplySystemVisual.js"
SHELL_QML="$ROOT/shell.qml"
REGISTRY="$ROOT/js/settings/SettingsPageRegistry.js"

qsw_assert_contains "$MODULES" 'text: "Лаунчер"' 'Launcher module title'
qsw_assert_contains "$MODULES" 'checked: Config.launcherEnabled' 'Launcher enabled state'
qsw_assert_contains "$MODULES" 'targetProperty: "launcherWidth"' 'Launcher width setting belongs to Modules'
qsw_assert_contains "$MODULES" 'targetProperty: "launcherHeight"' 'Launcher height setting belongs to Modules'
for field_id in launcherWidthField launcherHeightField; do
    qsw_assert_section_contains "$MODULES" "id: $field_id" 'targetProperty:' 'step: 1' "$field_id uses one-unit step"
    qsw_assert_section_contains "$MODULES" "id: $field_id" 'targetProperty:' 'wheelStep: 1' "$field_id uses one-unit wheel step"
    qsw_assert_section_not_contains "$MODULES" "id: $field_id" 'targetProperty:' 'shiftWheelMultiplier' "$field_id uses shared Shift-wheel default"
done
qsw_assert_not_contains "$LAUNCHER" 'targetProperty: "launcherWidth"' 'Launcher width not duplicated on Launcher tab'
qsw_assert_not_contains "$LAUNCHER" 'targetProperty: "launcherHeight"' 'Launcher height not duplicated on Launcher tab'
qsw_assert_contains "$LAUNCHER" 'heading: "Элемент списка"' 'Launcher list item group heading'
qsw_assert_contains "$LAUNCHER" 'heading: "Окно лаунчера"' 'Launcher window group heading'
qsw_assert_contains "$LAUNCHER" 'label: "Фон окна лаунчера"' 'Launcher background label'
qsw_assert_contains "$MODULES" 'onClicked: settings.resetModuleRow("launcher")' 'Launcher overview Reset action'
qsw_assert_contains "$META" 'var moduleNames = ["time"' 'module catalog begins with time'
qsw_assert_contains "$META" '"networks","notifications","dashboard","powerWindow"]' 'Power Window included in module catalog'
qsw_assert_contains "$MODULES" 'model: settings.moduleNames' 'module repeater uses shared catalog'
qsw_assert_contains "$MODULES" 'moduleRow.moduleName === "notifications"' 'Notifications row specialization'
qsw_assert_contains "$MODULES" 'modulesSection.writeNotificationsGeometry(index, n)' 'Notifications geometry persistence'
qsw_assert_before "$MODULES" 'model: settings.moduleNames' 'id: launcherModuleRow' 'Launcher row follows the module repeater'
qsw_assert_contains "$REGISTRY" '{ id: "launcher", defaultLabel: "Общее", groupId: "launcher", description:' 'Launcher root page registry entry'
for page_id in launcherSearch launcherTabs launcherProjects launcherActions launcherAnimation launcherApplications; do
    qsw_assert_contains "$REGISTRY" 'groupId: "launcher"' "$page_id belongs to Launcher group"
    qsw_assert_contains "$REGISTRY" "id: \"$page_id\"" "$page_id registry entry"
done
qsw_assert_contains "$LAUNCHER" 'function isLauncherSettingsPage(pageId)' 'Launcher page classifier'
qsw_assert_contains "$LAUNCHER" 'root.isLauncherSettingsPage(host.currentPageId)' 'Launcher subtab uses page classifier'
qsw_assert_not_contains "$LAUNCHER" 'property int currentLauncherSubTab' 'no duplicate Launcher subtab state'
qsw_assert_contains "$CONFIG" 'property bool launcherEnabled: SettingsDefaults.value("launcherEnabled")' 'Launcher enabled config default'
qsw_assert_contains "$DEFAULTS" 'launcherEnabled: true' 'Launcher enabled settings default'
qsw_assert_contains "$PERSIST" 'launcherEnabled: config.launcherEnabled' 'Launcher enabled persistence'
qsw_assert_contains "$APPLY" 'if (o.launcherEnabled !== undefined) Config.launcherEnabled = !!o.launcherEnabled' 'Launcher enabled apply path'
qsw_assert_contains "$SHELL_QML" 'if (!Config.launcherEnabled) return' 'disabled Launcher prevents IPC launch'
qsw_assert_contains "$SHELL_QML" 'function onLauncherEnabledChanged()' 'Launcher enabled lifecycle handler'

echo 'Launcher module row, dimension steps, persistence, IPC guard, and non-duplicated Launcher tab: OK'
