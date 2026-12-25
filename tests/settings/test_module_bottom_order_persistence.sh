#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SETTINGS="$ROOT/Settings.qml"
HELPER="$ROOT/js/settings/SettingsBottomOrder.js"
PERSISTENCE="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyState.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPES="$ROOT/js/settings/SettingsScopeRegistry.js"
SECTION="$ROOT/components/settings/sections/SettingsModulesSection.qml"
SHELL_QML="$ROOT/shell.qml"
SORTER="$ROOT/components/settings/primitives/SettingsSortOrder.qml"
CHECK="$ROOT/CHECK.sh"

qsw_assert_contains "$SETTINGS" 'readonly property var defaultModuleBottomOrder:' 'default module order is centralized'
qsw_assert_section_not_contains "$SETTINGS" 'readonly property var defaultModuleBottomOrder:' 'property var moduleBottomOrder:' '"networks"' 'dedicated Networks window is excluded from shared Bottom item ordering'
qsw_assert_section_not_contains "$SETTINGS" 'readonly property var defaultModuleBottomOrder:' 'property var moduleBottomOrder:' '"calendar"' 'dedicated Calendar window is excluded from shared Bottom item ordering'
qsw_assert_contains "$SETTINGS" 'property var moduleBottomOrder: defaultModuleBottomOrder.slice(0)' 'runtime order starts with a detached copy of defaults'
qsw_assert_contains "$HELPER" 'function normalize(order, defaults)' 'module order has a stable normalizer'
qsw_assert_contains "$HELPER" 'allowed.indexOf(candidate) < 0' 'unknown modules are rejected'
qsw_assert_contains "$HELPER" 'result.indexOf(candidate) >= 0' 'duplicate modules are rejected'
qsw_assert_contains "$HELPER" 'function zValue(order, moduleName)' 'the helper derives actual QQuickItem stacking priority'
qsw_assert_contains "$HELPER" 'return index < 0 ? 0 : values.length - index' 'the first SettingsSortOrder entry is the topmost module'
qsw_assert_contains "$PERSISTENCE" 'moduleBottomOrder: cloneValue(owner.moduleBottomOrder || owner.defaultModuleBottomOrder || [])' 'settings snapshots preserve the selected order'
qsw_assert_contains "$PERSISTENCE" 'managedKeys.push("moduleBottomOrder")' 'sparse settings writes manage the root order key'
qsw_assert_contains "$APPLY" '.import "SettingsBottomOrder.js" as BottomOrder' 'profile loading imports the order normalizer'
qsw_assert_contains "$APPLY" 'owner.moduleBottomOrder = BottomOrder.normalize(o.moduleBottomOrder, bottomOrderDefaults)' 'profile loading restores a complete valid order'
qsw_assert_contains "$RESETS" '.import "SettingsBottomOrder.js" as BottomOrder' 'module reset imports the order normalizer'
qsw_assert_contains "$RESETS" 'owner.moduleBottomOrder = BottomOrder.normalize(profile.moduleBottomOrder, bottomOrderDefaults)' 'module reset restores the active profile order'
qsw_assert_contains "$SCOPES" 'if (root === "moduleBottomOrder") return true' 'Modules Save scope includes the order field'
qsw_assert_contains "$SECTION" 'host.currentPageSubTabs' 'Modules page renders the shared horizontal subtab model'
qsw_assert_contains "$SECTION" 'host.currentPageSubTabIndex === 1' 'Bottom order editor is isolated in the second Modules subtab'
qsw_assert_contains "$SECTION" 'host.currentPageSubTabIndex === 0' 'regular module controls stay in the first Modules subtab'
qsw_assert_contains "$SECTION" 'heading: "Порядок наложения Bottom-модулей"' 'module page contains the shared order editor'
qsw_assert_contains "$SECTION" 'settingsSearchSubTabIndex: 1' 'Bottom order search results route to the Order subtab'
qsw_assert_contains "$SECTION" 'settingsSubTabHasChanges("modules", index)' 'the Order subtab exposes its own dirty indicator'

qsw_assert_contains "$SECTION" 'SettingsSortOrder {' 'order editor uses the shared drag-sort primitive'
qsw_assert_contains "$SECTION" 'orderIds: settings.moduleBottomOrder' 'order UI reads the profile-backed value'
qsw_assert_contains "$SECTION" 'settings.moduleBottomOrder = nextOrderIds.slice(0)' 'drag commits a detached order array'
qsw_assert_contains "$SECTION" 'settings.save()' 'dragged order is persisted immediately'
qsw_assert_contains "$SECTION" 'первый модуль отображается поверх остальных' 'UI describes top-first stacking semantics'
qsw_assert_contains "$SORTER" 'root.reordered(next)' 'sort primitive emits the final order'
qsw_assert_count "$CHECK" 'run_test "$ROOT/tests/shared-ui/test_bottom_shared_surface_z_order.sh"' 1 'shared surface test is registered exactly once'
qsw_assert_count "$CHECK" 'run_test "$ROOT/tests/settings/test_module_bottom_order_persistence.sh"' 1 'settings order test is registered exactly once'
qsw_assert_count "$CHECK" 'run_test "$ROOT/tests/infrastructure/test_bottom_module_z_order_qml_suite.sh"' 1 'Bottom z-order QML suite is registered exactly once'

for file in "$SETTINGS" "$HELPER" "$PERSISTENCE" "$APPLY" "$RESETS" "$SCOPES" "$SECTION" "$SHELL_QML"; do
    qsw_assert_delimiter_balance "$file" "balanced QML/JS delimiters: ${file#$ROOT/}"
done
printf 'Bottom-module order defaults, z semantics, profile persistence, Modules reset/save scope and drag UI: OK\n'
