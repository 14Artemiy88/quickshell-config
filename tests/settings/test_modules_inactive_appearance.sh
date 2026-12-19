#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SECTION="$ROOT/components/settings/sections/SettingsModulesSection.qml"
SORTER="$ROOT/components/settings/primitives/SettingsSortOrder.qml"
CHECK="$ROOT/CHECK.sh"

# The enable checkbox must remain clear and interactive; only the dependent
# appearance/geometry/profile controls are muted while the module is off.
qsw_assert_contains "$SECTION" 'property bool moduleEnabled: settings[moduleName] !== false' 'module overview rows react to the saved module-enabled flag'
qsw_assert_contains "$SECTION" 'opacity: moduleRow.moduleEnabled ? 1 : 0.76' 'the enable checkbox remains legible and usable in the inactive state'
qsw_assert_contains "$SECTION" 'opacity: moduleRow.moduleEnabled ? 1 : 0.42' 'module geometry and appearance controls are muted when disabled'
qsw_assert_contains "$SECTION" 'settings[moduleRow.moduleName] = checked' 'muted module rows can still be re-enabled from their checkbox'
qsw_assert_contains "$SECTION" 'property bool moduleEnabled: Config.launcherEnabled !== false' 'Launcher uses its own enabled setting for row styling'
qsw_assert_contains "$SECTION" 'opacity: launcherModuleRow.moduleEnabled ? 1 : 0.42' 'Launcher geometry and appearance controls are muted when disabled'
qsw_assert_contains "$SECTION" 'Config.launcherEnabled = checked' 'muted Launcher row can still be re-enabled'

# Disabled Bottom modules stay in the user's saved stacking order and may still
# be reordered; only their row presentation changes.
qsw_assert_contains "$SECTION" 'enabled: settings[moduleId] !== false' 'Bottom-order items carry the current module-enabled state'
qsw_assert_contains "$SECTION" 'Выключенные модули показаны серым' 'the order help explains the inactive appearance'
qsw_assert_contains "$SORTER" 'property bool itemEnabled: !modelData || modelData.enabled !== false' 'sort rows default to active unless explicitly disabled'
qsw_assert_contains "$SORTER" 'opacity: itemEnabled ? 1 : 0.48' 'inactive sort rows are visually muted without being removed'
qsw_assert_contains "$SORTER" 'root.moveItem(fromIndex, toIndex)' 'inactive rows remain available to the existing reorder interaction'
qsw_assert_count "$CHECK" 'run_test "$ROOT/tests/settings/test_modules_inactive_appearance.sh"' 1 'inactive module appearance test is registered exactly once'

qsw_assert_delimiter_balance "$SECTION" 'Modules settings QML delimiters'
qsw_assert_delimiter_balance "$SORTER" 'SettingsSortOrder QML delimiters'
echo 'inactive module styling in Modules overview, Launcher row and Bottom module order: OK'
