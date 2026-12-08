#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
WINDOW="$ROOT/components/PowerWindow.qml"
APPLY="$ROOT/js/settings/SettingsApplyCore.js"
PERSISTENCE="$ROOT/js/settings/SettingsPersistence.js"
RESET="$ROOT/js/settings/SettingsResets.js"

# The visible action array is profile-reactive. Selection must follow the
# selected action ID across an order change, not keep a stale numeric index.
qsw_assert_contains "$WINDOW" 'property string selectedActionId: ""' 'Power Window tracks selection by stable action ID'
qsw_assert_contains "$WINDOW" 'function actionIndexById(actionId)' 'Power Window can resolve the selected ID after a profile update'
qsw_assert_contains "$WINDOW" 'function setSelectedActionIndex(index)' 'All selection changes update both index and stable ID'
qsw_assert_contains "$WINDOW" 'root.selectedActionId = String(root.actions[nextIndex].id || "")' 'Selected ID is synchronized with the visible action'
qsw_assert_contains "$WINDOW" 'function reconcileSelectedAction()' 'Action list updates reconcile selection'
qsw_assert_contains "$WINDOW" 'root.actionIndexById(root.selectedActionId)' 'A reordered action resolves its stable selection ID'
qsw_assert_contains "$WINDOW" 'root.selectedActionIndex = nextIndex' 'A reordered action retains selection at its new index'
qsw_assert_section_contains "$WINDOW" 'onActionsChanged:' 'onOpenChanged:' 'root.reconcileSelectedAction()' 'The live visible list revalidates the selected action'
qsw_assert_section_contains "$WINDOW" 'onActionsChanged:' 'onOpenChanged:' 'root.pendingAction = ""' 'Confirmation is canceled when its action is hidden by a profile change'
qsw_assert_section_contains "$WINDOW" 'onOpenChanged:' 'Component.onCompleted:' 'root.setSelectedActionIndex(-1)' 'Opening and closing clears the previous selection'
qsw_assert_section_contains "$WINDOW" 'function moveActionSelection(direction)' 'function handleNavigationKey(event)' 'root.setSelectedActionIndex(nextIndex)' 'Arrow navigation keeps the selected ID synchronized'
qsw_assert_contains "$WINDOW" 'root.setSelectedActionIndex(index)' 'Pointer selection keeps the selected ID synchronized'

# Profile apply, page Save and page Reset all assign normalized fresh arrays;
# those assignments notify the Power Window binding while it remains open.
qsw_assert_contains "$APPLY" 'Config.powerWindowEnabledActions = PowerWindowActions.normalizeEnabledActions(o.powerWindowEnabledActions)' 'Profile switching applies a fresh enabled-action array'
qsw_assert_contains "$APPLY" 'Config.powerWindowActionOrder = PowerWindowActions.normalizeActionOrder(o.powerWindowActionOrder)' 'Profile switching applies a fresh action-order array'
qsw_assert_contains "$PERSISTENCE" 'powerWindowEnabledActions: PowerWindowActions.normalizeEnabledActions(config.powerWindowEnabledActions)' 'Saved profiles retain enabled actions'
qsw_assert_contains "$PERSISTENCE" 'powerWindowActionOrder: PowerWindowActions.normalizeActionOrder(config.powerWindowActionOrder)' 'Saved profiles retain action order'
qsw_assert_contains "$RESET" 'config.powerWindowEnabledActions = PowerWindowActions.normalizeEnabledActions(' 'Page Reset reassigns the enabled-action list'
qsw_assert_contains "$RESET" 'config.powerWindowActionOrder = PowerWindowActions.normalizeActionOrder(' 'Page Reset reassigns the action order'

for file in "$WINDOW" "$APPLY" "$PERSISTENCE" "$RESET"; do
  qsw_assert_delimiter_balance "$file" "Live Power profile-update delimiter balance: ${file#$ROOT/}"
done
printf 'Power Window live profile/order updates and stable selection: PASS\n'
