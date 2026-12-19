#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
HELPER="$ROOT/js/timer/TimerOptionsSelection.js"
MOUSE_ACTIONS="$ROOT/js/timer/TimerMouseActions.js"
WIDGET="$ROOT/components/TimerWidget.qml"
SHELL="$ROOT/shell.qml"
OPTIONS="$ROOT/components/TimerOptions.qml"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyTimerPlayer.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
SETTINGS="$ROOT/components/settings/sections/SettingsTimersSection.qml"
QML_SUITE="$ROOT/tests/qml/timer/options_selection.qml"

for token in 'function captureClosingSelection(activeSelection, nextSelectedFile)' 'function requestSelection(currentFile, pendingFile, closing, requestedFile)' 'if (current === requested)' 'if (current !== "")' 'if (requested === current || requested === pending)' 'function takePendingFile(pendingFile)' 'function discardPendingFile(pendingFile, removedFile)' 'function shouldCloseOptionsForMiddleClick(selectedFile, clickedFile)' 'function shouldCloseOptionsForTimerAction(selectedFile, clickedFile)'; do
    qsw_assert_contains "$HELPER" "$token" 'Timer options selection state helper'
done
for token in 'function actionIds()' 'function actionLabels()' 'function normalizeAction(value, fallback)' 'function normalizeAdjustStep(value)' 'function actionForButton(button, leftAction, middleAction, rightAction)' 'function usesAdjustStep(leftAction, middleAction, rightAction)' '"none"' '"increase_time"' '"decrease_time"'; do
    qsw_assert_contains "$MOUSE_ACTIONS" "$token" 'Timer mouse action helper'
done
for token in 'TimerOptionsSelection.js' 'TimerMouseActions.js' 'property string pendingOptionsFile: ""' 'property bool optionsClosing: false' 'function requestOptionsForFile(file)' 'function removeTimerFromMiddleClick(file)' 'function updateTimerColorFromRightClick(file)' 'function performTimerMouseAction(button, file)' 'function takePendingOptionsFile()' 'function captureOptionsClosingAnchor()' 'function clearOptionsClosingAnchor()' 'property bool optionsClosingRowCenterYValid: false' 'TimerOptionsSelection.resolveAnchorRowCenterY(' 'TimerMouseActions.actionForButton('; do
    qsw_assert_contains "$WIDGET" "$token" 'TimerWidget options/mouse action lifecycle'
done
qsw_assert_contains "$SHELL" 'timerWidget.performTimerMouseAction(mouse.button, timerFile)' 'fullscreen overlay uses the same configurable mouse action dispatcher'
qsw_assert_contains "$WIDGET" 'root.performTimerMouseAction(mouse.button, timerData.file)' 'direct timer rows use the configurable mouse action dispatcher'
for action in none options delete toggle_pause random_color restart increase_time decrease_time; do
    qsw_assert_contains "$WIDGET" "case \"$action\":" "Timer mouse action dispatcher supports $action"
done
qsw_assert_contains "$WIDGET" '"toggle_pause"' 'pause action uses the timer backend command'
qsw_assert_contains "$WIDGET" '"refresh"' 'restart action uses the existing interval refresh command'
qsw_assert_contains "$WIDGET" '"up"' 'increase action uses the existing timer up command'
qsw_assert_contains "$WIDGET" '"down"' 'decrease action uses the existing timer down command'
qsw_assert_contains "$WIDGET" 'TimerMouseActions.normalizeAdjustStep(Config.timerMouseAdjustStep)' 'mouse adjustment uses its independent configured step'

# Every mouse action is persisted, applied, profile-reset and dirty-scoped.
for key in timerMouseLeftAction timerMouseMiddleAction timerMouseRightAction timerMouseAdjustStep; do
    qsw_assert_contains "$CONFIG" "property $([ "$key" = timerMouseAdjustStep ] && echo int || echo string) $key:" "$key has a Config property"
    qsw_assert_contains "$DEFAULTS" "$key:" "$key has a default"
    qsw_assert_contains "$PERSIST" "$key: config.$key" "$key is persisted in profiles"
    qsw_assert_contains "$APPLY" "$key" "$key is normalized on profile apply"
    qsw_assert_contains "$RESETS" "\"$key\"" "$key participates in Timer Reset"
    qsw_assert_contains "$SCOPES" "$key" "$key belongs to the Timer dirty/save scope"
done
for token in 'TimerMouseActions.normalizeAction(' 'timerMouseActionFields' 'if ([1, 5, 10].indexOf(normalizedTimerMouseAdjustStep) >= 0)' 'p.timerMouseAdjustStep'; do
    qsw_assert_contains "$SCHEMA" "$token" "Settings schema validates $token"
done
qsw_assert_section_contains "$RESETS" 'var timerDefaultKeys = [' 'for (var timerDefaultIndex' '"timerMouseLeftAction"' 'legacy Timer profiles without pointer-action values inherit current defaults'
qsw_assert_section_contains "$RESETS" 'var timerDefaultKeys = [' 'for (var timerDefaultIndex' '"timerMouseAdjustStep"' 'legacy Timer profiles without a mouse step inherit the current default'
for token in 'heading: "Действия мыши"' 'label: "ЛКМ"' 'label: "СКМ"' 'label: "ПКМ"' 'model: root.timerMouseActionLabels' 'settingsSearchLabel: "Действие ЛКМ таймера"'; do
    qsw_assert_contains "$SETTINGS" "$token" "Timer mouse Settings UI contains $token"
done
qsw_assert_contains "$SETTINGS" 'TimerMouseActions.usesAdjustStep(' 'the time step row appears only when a mouse action adjusts time'
qsw_assert_contains "$SETTINGS" 'changeKeys: ({ keys: ["timerMouseLeftAction", "timerMouseMiddleAction", "timerMouseRightAction", "timerMouseAdjustStep"] })' 'the complete mouse action editor is tracked as one Settings scope'
qsw_assert_contains "$SETTINGS" 'timerMouseAdjustStepBox' 'independent mouse time adjustment step is selectable'
qsw_assert_contains "$MOUSE_ACTIONS" '"Ничего"' 'Nothing is visible as the first action label'
qsw_assert_contains "$MOUSE_ACTIONS" '10' 'ten-minute mouse step is available'

# The outgoing popup lifecycle, anchor and closing data remain unchanged.
qsw_assert_contains "$WIDGET" 'TimerOptionsSelection.requestSelection(' 'TimerWidget delegates click state to the selection helper'
qsw_assert_contains "$WIDGET" 'function timerFileAtPoint(localX, localY)' 'TimerWidget exposes row hit-testing for the fullscreen overlay'
qsw_assert_contains "$SHELL" 'timerWidget.captureOptionsClosingAnchor()' 'popup closes with a frozen selected-row anchor'
qsw_assert_contains "$SHELL" 'timerWidget.clearOptionsClosingAnchor()' 'frozen row anchor is cleared after close/open handoff'
qsw_assert_contains "$SHELL" 'timerWidget.takePendingOptionsFile()' 'shell consumes the queued timer after close'
qsw_assert_contains "$OPTIONS" 'function finishCloseOnce()' 'existing popup animation completion remains authoritative'
qsw_assert_contains "$OPTIONS" 'closingSelection = TimerOptionsSelection.captureClosingSelection(selected, selectedFile)' 'TimerOptions preserves the outgoing timer snapshot'
qsw_assert_contains "$OPTIONS" 'readonly property var displaySelection: root.selected || root.closingSelection' 'Timer options retain selected timer data during exit'
qsw_assert_contains "$OPTIONS" 'closingSelection = null' 'outgoing timer snapshot is released after exit'
[[ "$(grep -c 'Test\.runCase(' "$QML_SUITE" || true)" -eq 18 ]] || { echo 'Timer mouse action QML suite case count mismatch' >&2; exit 1; }
qsw_assert_delimiter_balance "$MOUSE_ACTIONS" 'Timer mouse action helper delimiters'
qsw_assert_delimiter_balance "$HELPER" 'Timer options selection helper delimiters'
qsw_assert_delimiter_balance "$WIDGET" 'TimerWidget selection/mouse action delimiters'
qsw_assert_delimiter_balance "$SHELL" 'shell TimerOptions lifecycle delimiters'
qsw_assert_delimiter_balance "$SETTINGS" 'Timer Settings mouse action editor delimiters'
qsw_assert_contains "$ROOT/CHECK.sh" 'test_timer_options_selection_state.sh' 'Timer options selection state test is registered'

echo 'Timer options selection and configurable pointer actions: PASS'
