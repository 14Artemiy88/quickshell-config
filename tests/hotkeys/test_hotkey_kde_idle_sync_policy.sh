#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
MANAGER="$ROOT/components/hotkeys/HotkeyManager.qml"

# Opening/closing ordinary Settings or Dashboard UI must never trigger a
# KGlobalAccel registration pass. Registration is needed at manager startup,
# for changed profile bindings, and after a real lifecycle/backend transition.
qsw_assert_not_contains "$MANAGER" 'onSettingsVisibleChanged() { root.syncKdeGlobalBindings() }' \
    'Opening/closing Settings does not synchronize unchanged shortcuts'
qsw_assert_not_contains "$MANAGER" 'onDashboardVisibleChanged() { root.syncKdeGlobalBindings() }' \
    'Opening/closing Dashboard does not synchronize unchanged shortcuts'
qsw_assert_not_contains "$MANAGER" 'onNotificationsChanged() { root.syncKdeGlobalBindings() }' \
    'Notification module availability does not rewrite global shortcut assignments'
qsw_assert_contains "$MANAGER" 'function onHotkeyBindingsChanged() { root.handleHotkeyBindingsChanged() }' \
    'Only a changed binding after persisted settings load is applied'
qsw_assert_contains "$MANAGER" 'function changedKdeBindingActionIds(previousSignature, nextSignature)' \
    'Profile changes are mapped to the affected global action only'
qsw_assert_contains "$MANAGER" 'targetActionIds = changedKdeBindingActionIds(kdeLastBindingSignature, requestedSignature)' \
    'Unchanged global actions are not rewritten after a profile edit'
qsw_assert_contains "$MANAGER" 'root.initializeKdeBindingsAfterSettingsLoad()' \
    'Global actions are attached only after persisted settings finish loading'
qsw_assert_contains "$MANAGER" 'function onHotkeyCaptureActiveChanged() { root.syncKdeGlobalBindings() }' \
    'Shortcut capture still suspends and restores global actions'
qsw_assert_contains "$MANAGER" 'function onSettingsMoveModeChanged() { root.syncKdeGlobalBindings() }' \
    'Settings move mode still suspends and restores global actions'
qsw_assert_contains "$MANAGER" 'function onLayoutEditModeChanged() { root.syncKdeGlobalBindings() }' \
    'Layout edit mode still suspends and restores global actions'
qsw_assert_contains "$MANAGER" 'function consumeKdeSignalLine(line)' \
    'Backend-owner changes remain monitored'

printf 'KDE hotkey idle sync policy: PASS\n'
