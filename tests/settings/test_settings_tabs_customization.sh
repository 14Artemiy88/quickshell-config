#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WIDGET="$ROOT/components/settings/SettingsWidget.qml"
CONTROLLER="$ROOT/components/settings/SettingsNavigationController.qml"
NAV="$ROOT/components/settings/SettingsNavigation.qml"
REGISTRY="$ROOT/js/settings/SettingsPageRegistry.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
PROFILES="$ROOT/js/settings/SettingsProfiles.js"
WINDOW="$ROOT/components/settings/sections/SettingsWindowSection.qml"
CONFIG="$ROOT/Config.qml"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyCore.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
source "$ROOT/tests/lib/assertions.sh"

# The hierarchical group/page model is canonical; the former flat list exists only for migration cleanup.
qsw_assert_not_contains "$CONFIG" 'property var settingsTabOrder:' 'flat settingsTabOrder is not a runtime Config property'
qsw_assert_contains "$CONFIG" 'property var settingsNavigationOrder:' 'hierarchical navigation order is persisted in Config'
qsw_assert_contains "$CONFIG" 'property var settingsTabLabels:' 'custom labels remain a separate Config override'
qsw_assert_not_contains "$DEFAULTS" 'settingsTabOrder:' 'new profiles do not emit the obsolete flat list'
qsw_assert_contains "$DEFAULTS" 'settingsNavigationOrder: ({' 'new profiles define hierarchical navigation order'
qsw_assert_contains "$DEFAULTS" 'settingsTabLabels:' 'new profiles define the labels map'
qsw_assert_contains "$PERSIST" 'settingsNavigationOrder: cloneValue(owner && typeof owner.normalizeSettingsNavigationOrder' 'persistence normalizes hierarchical ordering'
qsw_assert_contains "$PERSIST" 'settingsTabLabels: cloneValue(config.settingsTabLabels' 'persistence saves labels separately'
qsw_assert_contains "$PERSIST" 'managedKeys.indexOf("settingsTabOrder")' 'persistence removes the legacy flat key'
qsw_assert_contains "$APPLY" 'Config.settingsNavigationOrder = normalizeNavigationOrderForOwner(owner, o.settingsNavigationOrder)' 'profile applies normalized hierarchical order'
qsw_assert_contains "$APPLY" 'legacyNavigationOrderForOwner(owner, o.settingsTabOrder)' 'profile migration accepts legacy flat order'
qsw_assert_contains "$APPLY" 'normalizeSettingsTabLabels(o.settingsTabLabels, Config.settingsTabLabels)' 'profile applies normalized labels'
qsw_assert_contains "$PROFILES" 'delete value.settingsTabOrder' 'profile normalization removes legacy flat key'
qsw_assert_contains "$PROFILES" 'delete expanded.settingsTabOrder' 'expanded profiles do not retain legacy flat key'
qsw_assert_contains "$RESETS" '"settingsNavigationOrder", "settingsTabLabels"' 'Reset uses only canonical navigation keys'

qsw_assert_contains "$REGISTRY" '{ id: "settingsWindow", saveScope: "settingsWindow", subTabs: ["Интерфейс", "Окно настроек", "Вкладки"] }' 'settings window retains its three subtabs'
qsw_assert_contains "$CONTROLLER" 'SettingsPageRegistry.normalizeNavigationOrder(Config.settingsNavigationOrder)' 'controller reads normalized registry order'
qsw_assert_contains "$CONTROLLER" 'function moveSettingsTabWithinGroupTo(groupId, id, toIndex)' 'controller supports reordering within a group'
qsw_assert_contains "$CONTROLLER" 'function moveSettingsTabToGroup(id, targetGroupId, toIndex)' 'controller supports moving pages between groups'
qsw_assert_contains "$CONTROLLER" 'function setSettingsTabLabel(id, value)' 'controller supports custom labels'
qsw_assert_contains "$WIDGET" 'readonly property var settingsNavigationGroups:' 'widget exposes hierarchical groups'
qsw_assert_contains "$WIDGET" 'function moveSettingsTabToGroup(id, targetGroupId, toIndex)' 'widget exposes group transfer API'
qsw_assert_contains "$NAV" 'model: root.navigationGroups' 'sidebar renders navigation groups'
qsw_assert_contains "$WINDOW" 'text: "Вкладки панели настроек"' 'settings window page labels the customization area'
qsw_assert_contains "$WINDOW" 'model: host ? host.settingsNavigationGroups : []' 'customization UI renders current groups'
qsw_assert_contains "$WINDOW" 'host.setSettingsTabLabel(modelData.id, text)' 'customization UI edits labels'
qsw_assert_contains "$WINDOW" 'host.moveSettingsTabToGroup(pageId, targetGroupId, targetIndex)' 'customization UI supports cross-group moves'
qsw_assert_contains "$WINDOW" 'allowSingleItemDrag: true' 'single-page groups remain draggable'
qsw_assert_contains "$SCOPES" '{ keys: ["settingsNavigationOrder", "settingsTabLabels"] }' 'sidebar dirty state tracks only canonical navigation keys'

echo 'settings sidebar hierarchical groups, labels, cross-group drag and legacy cleanup: OK'
