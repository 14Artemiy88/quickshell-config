#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
HELPER="$ROOT/js/power/PowerWindowActions.js"
WINDOW="$ROOT/components/PowerWindow.qml"
SECTION="$ROOT/components/settings/sections/SettingsPowerWindowSection.qml"
HOTKEYS="$ROOT/components/settings/sections/SettingsHotkeysSection.qml"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSISTENCE="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyCore.js"
SCOPE="$ROOT/js/settings/SettingsScopeRegistry.js"
RESET="$ROOT/js/settings/SettingsResets.js"
SUBTABS="$ROOT/js/settings/SettingsSubTabScopes.js"

[[ -s "$HELPER" ]] || fail 'Power action helper is missing'
qsw_assert_contains "$DEFAULTS" 'powerWindowEnabledActions: ["lock", "suspend", "hibernate", "reboot", "poweroff"]' 'All actions enabled by default'
qsw_assert_contains "$DEFAULTS" 'powerWindowActionOrder: ["lock", "suspend", "hibernate", "reboot", "poweroff"]' 'Default action order is stable'
qsw_assert_contains "$CONFIG" 'powerWindowEnabledActions: SettingsDefaults.value("powerWindowEnabledActions")' 'Action visibility comes from the centralized defaults table'
qsw_assert_contains "$CONFIG" 'powerWindowActionOrder: SettingsDefaults.value("powerWindowActionOrder")' 'Action order comes from the centralized defaults table'
qsw_assert_contains "$HELPER" 'function normalizeEnabledActions(values)' 'Enabled actions are normalized'
qsw_assert_not_contains "$HELPER" 'function isLegacyFullActionSet(values)' 'The four remaining actions are not reinterpreted as a pre-hibernate profile during each UI read'
qsw_assert_contains "$HELPER" '"hibernate"' 'Hibernate is a supported Power Window action'
qsw_assert_contains "$WINDOW" '["systemctl", "hibernate"]' 'Hibernate invokes systemctl hibernate'
qsw_assert_contains "$WINDOW" 'Config.powerWindowHibernateIcon' 'Hibernate icon is profile-configurable'
qsw_assert_contains "$HELPER" 'return result.length > 0 ? result : ACTION_IDS.slice()' 'At least one action stays enabled after malformed profile data'
qsw_assert_contains "$HELPER" 'function normalizeActionOrder(values)' 'Action order is normalized'
qsw_assert_contains "$HELPER" 'function setActionEnabled(values, actionId, enabled)' 'Visibility changes use a shared helper'
qsw_assert_contains "$HELPER" 'result.length > 1' 'The final visible action cannot be disabled'
qsw_assert_contains "$HELPER" 'function visibleActions(allActions, enabledValues, orderValues)' 'Runtime list filters by visibility and order'
qsw_assert_contains "$WINDOW" 'PowerWindowActions.visibleActions(' 'Power window consumes the normalized visible list'
qsw_assert_contains "$HELPER" 'function gridColumns(actionCount)' 'Action-count layout helper selects the right number of columns'
qsw_assert_contains "$HELPER" 'function isCenteredGridItem(actionCount, index)' 'Single and odd-count action rows can be centered'
qsw_assert_contains "$HELPER" 'function gridColumnSpan(actionCount, index)' 'Odd final action spans the grid for centering'
qsw_assert_contains "$HELPER" 'function cardPreferredWidth(panelWidth, actionCount)' 'Card width is calculated from the available panel width'
qsw_assert_contains "$HELPER" 'function panelHeight(actionCount, confirmationPending)' 'Panel height adapts to action count and confirmation state'
qsw_assert_contains "$WINDOW" 'var itemsInRow = Math.min(columns, count - row * columns)' 'Arrow navigation handles partial rows'
qsw_assert_contains "$SECTION" 'heading: "Кнопки окна питания"' 'Power settings appear on their standalone settings page'
qsw_assert_contains "$SECTION" 'PowerWindowActions.setActionEnabled(' 'Visibility toggles commit the normalized enabled list'
qsw_assert_contains "$SECTION" 'SettingsSortOrder {' 'Power actions reuse the shared sorting primitive'
qsw_assert_contains "$SECTION" 'onReordered: function(nextOrderIds)' 'Sorting writes the selected order'
qsw_assert_contains "$SECTION" 'enabled: !checked || root.powerActionEnableCount() > 1' 'The last enabled action is protected in the UI'
qsw_assert_contains "$PERSISTENCE" 'powerWindowEnabledActions: PowerWindowActions.normalizeEnabledActions(config.powerWindowEnabledActions)' 'Enabled actions are saved in the snapshot'
qsw_assert_contains "$PERSISTENCE" 'powerWindowActionOrder: PowerWindowActions.normalizeActionOrder(config.powerWindowActionOrder)' 'Action order is saved in the snapshot'
qsw_assert_contains "$PERSISTENCE" 'powerWindowHibernateIcon: config.powerWindowHibernateIcon' 'Per-action icon settings are saved in profiles'
qsw_assert_contains "$APPLY" 'var powerWindowIconRoles = ["Lock", "Suspend", "Hibernate", "Reboot", "Poweroff"]' 'Profile load restores every per-action icon style'
qsw_assert_contains "$RESET" 'var powerWindowIconRoles = ["Lock", "Suspend", "Hibernate", "Reboot", "Poweroff"]' 'Page Reset restores every per-action icon style'
qsw_assert_contains "$APPLY" 'Config.powerWindowEnabledActions = PowerWindowActions.normalizeEnabledActions(o.powerWindowEnabledActions)' 'Profile load restores enabled actions'
qsw_assert_contains "$APPLY" 'Config.powerWindowActionOrder = PowerWindowActions.normalizeActionOrder(o.powerWindowActionOrder)' 'Profile load restores action order'
qsw_assert_contains "$SCOPE" 'if (scope === "powerWindow") return startsWithAny(root, ["powerWindow", "animationPowerWindowVisibility"])' 'All Power Window action and animation settings have an independent profile scope'
qsw_assert_contains "$SCOPE" 'if (scope === "hotkeys") return root === "hotkeyBindings"' 'Hotkeys scope owns only hotkey bindings'
qsw_assert_contains "$RESET" 'config.powerWindowEnabledActions = PowerWindowActions.normalizeEnabledActions(' 'Power Window Reset restores visibility'
qsw_assert_contains "$RESET" 'config.powerWindowActionOrder = PowerWindowActions.normalizeActionOrder(' 'Power Window Reset restores action order'
qsw_assert_contains "$SUBTABS" '{ nested: { hotkeyBindings: ["shell.togglePowerWindow", "powerWindow.close"] } }' 'Power hotkey subtab tracks only the open/close bindings'
qsw_assert_not_contains "$HOTKEYS" 'powerWindowEnabledActions' 'Action visibility controls are removed from Hotkeys'
qsw_assert_not_contains "$HOTKEYS" 'powerWindowActionOrder' 'Action order controls are removed from Hotkeys'

for file in "$HELPER" "$WINDOW" "$SECTION" "$HOTKEYS" "$PERSISTENCE" "$APPLY" "$SCOPE" "$RESET" "$SUBTABS"; do
  qsw_assert_delimiter_balance "$file" "QML/JS delimiter balance: ${file#$ROOT/}"
done
printf 'Power-window action visibility, ordering and profile persistence: PASS\n'
