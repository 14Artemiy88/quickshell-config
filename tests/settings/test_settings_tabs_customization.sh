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
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
source "$ROOT/tests/lib/assertions.sh"

# The hierarchical group/page model is canonical; the former flat list exists only for migration cleanup.
qsw_assert_not_contains "$CONFIG" 'property var settingsTabOrder:' 'flat settingsTabOrder is not a runtime Config property'
qsw_assert_contains "$CONFIG" 'property var settingsNavigationOrder: SettingsDefaults.value("settingsNavigationOrder")' 'hierarchical navigation order is persisted in Config'
qsw_assert_contains "$CONFIG" 'property var settingsTabLabels: SettingsDefaults.value("settingsTabLabels")' 'custom labels remain a separate Config override'
qsw_assert_not_contains "$DEFAULTS" 'settingsTabOrder:' 'new profiles do not emit the obsolete flat list'
qsw_assert_contains "$DEFAULTS" 'settingsNavigationOrder: ({' 'new profiles define hierarchical navigation order'
qsw_assert_contains "$DEFAULTS" 'standalonePages: []' 'default navigation model includes an explicit standalone-page list'
qsw_assert_contains "$DEFAULTS" 'dashboard: false' 'Dashboard folder has a persisted collapsed-state default'
qsw_assert_contains "$PROFILES" 'dashboard: false' 'profile fallback retains Dashboard collapsed-state default'
qsw_assert_contains "$PERSIST" 'dashboard: false' 'persistence fallback retains Dashboard collapsed-state default'
qsw_assert_contains "$SCHEMA" '"dashboard", "launcher"' 'collapsed-state schema accepts Dashboard as a folder'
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
qsw_assert_contains "$CONTROLLER" 'function moveSettingsTabToStandalone(id)' 'controller supports extracting a page from a folder'
qsw_assert_contains "$CONTROLLER" 'function moveSettingsTabToStandaloneAt(id, targetPageId, afterTarget)' 'controller supports ordering standalone pages'
qsw_assert_contains "$CONTROLLER" 'SettingsPageRegistry.movePageToStandaloneRelativeTo(' 'cross-list standalone insertion uses the canonical navigation model'
qsw_assert_contains "$CONTROLLER" 'SettingsPageRegistry.moveStandalonePageToIndex(' 'standalone list reordering uses canonical final-index order'
qsw_assert_contains "$REGISTRY" 'function movePageToStandaloneRelativeTo(source, pageIdValue, targetPageIdValue, afterTarget)' 'navigation model supports before/after standalone drops'
qsw_assert_contains "$REGISTRY" 'standalonePages' 'navigation model persists standalone top-level pages'
qsw_assert_contains "$PROFILES" 'var savedStandaloneCandidates = Array.isArray(input.standalonePages) ? input.standalonePages : []' 'profile fallback preserves standalone page membership'
qsw_assert_contains "$APPLY" 'var savedStandaloneCandidates = Array.isArray(input.standalonePages) ? input.standalonePages : []' 'profile apply fallback preserves standalone page membership'
qsw_assert_contains "$CONTROLLER" 'function setSettingsTabLabel(id, value)' 'controller supports custom labels'
qsw_assert_contains "$WIDGET" 'readonly property var settingsNavigationGroups:' 'widget exposes hierarchical groups'
qsw_assert_contains "$WIDGET" 'function moveSettingsTabToGroup(id, targetGroupId, toIndex)' 'widget exposes group transfer API'
qsw_assert_contains "$WIDGET" 'function moveSettingsTabToStandalone(id)' 'widget exposes standalone transfer API'
qsw_assert_contains "$WIDGET" 'function moveSettingsTabToStandaloneAt(id, targetPageId, afterTarget)' 'widget exposes cross-list standalone insertion API'
qsw_assert_contains "$WIDGET" 'function moveSettingsTabWithinStandaloneTo(id, toIndex)' 'widget exposes standalone list reorder API'
qsw_assert_contains "$WIDGET" 'settingsNavigationEditorGroups: SettingsPageRegistry.navigationEditorGroupsForOrder(' 'widget exposes a combined standalone list only for the order editor'
qsw_assert_contains "$NAV" 'model: root.navigationGroups' 'sidebar renders navigation groups'
qsw_assert_contains "$WINDOW" 'text: "Вкладки панели настроек"' 'settings window page labels the customization area'
qsw_assert_contains "$WINDOW" 'model: host ? host.settingsNavigationEditorGroups : []' 'customization UI renders editable folder and combined standalone groups'
qsw_assert_contains "$WINDOW" 'host.setSettingsTabLabel(modelData.id, text)' 'customization UI edits labels'
qsw_assert_contains "$WINDOW" 'host.moveSettingsTabToGroup(pageId, targetGroupId, targetIndex)' 'customization UI supports cross-group moves'
qsw_assert_contains "$WINDOW" 'host.moveSettingsTabToStandalone(settingsNavigationPageOrderRow.modelData.id)' 'customization UI can extract a page from a folder'
qsw_assert_contains "$WINDOW" 'allowSingleItemDrag: true' 'single-page groups remain draggable'
qsw_assert_contains "$WINDOW" 'dropOnRowTarget: settingsNavigationPageGroup.groupData.standalone === true' 'standalone sorting resolves direct row drops to the target final index'
qsw_assert_contains "$WINDOW" 'Все отдельные вкладки сортируются как единый список' 'standalone drag ordering is explained in the UI'
qsw_assert_contains "$WINDOW" 'Переместить вкладку вне папки' 'folder extraction has an explicit UI action'
qsw_assert_contains "$WINDOW" 'groupData.standalone === true' 'combined standalone list is handled as a separate destination'
qsw_assert_contains "$WINDOW" 'pageGroupDropTargetStandalonePageId = targetPageId' 'dragging onto a standalone page records the target'
qsw_assert_contains "$WINDOW" 'for (var standaloneIndex = 0; standaloneIndex < standaloneRepeater.count; ++standaloneIndex)' 'cross-list drops can target every standalone row'
qsw_assert_contains "$WINDOW" 'host.moveSettingsTabToStandaloneAt(pageId, targetStandalonePageId, afterStandaloneTarget)' 'folder-to-standalone drop commits the new order'
qsw_assert_contains "$WINDOW" 'host.moveSettingsTabWithinStandaloneTo(' 'standalone rows commit through normal in-list reordering'
qsw_assert_contains "$WIDGET" 'dashboard: false' 'Dashboard collapse state is present in the widget fallback'
qsw_assert_contains "$REGISTRY" 'return "standalone:" + pageId' 'standalone tabs resolve to their own placement identity'
qsw_assert_contains "$SCOPES" '{ keys: ["settingsNavigationOrder", "settingsTabLabels"] }' 'sidebar dirty state tracks only canonical navigation keys'

echo 'settings sidebar hierarchical groups, labels, cross-group drag and legacy cleanup: OK'
