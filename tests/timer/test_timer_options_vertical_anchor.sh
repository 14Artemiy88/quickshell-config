#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
WIDGET="$ROOT/components/TimerWidget.qml"
SHELL_QML="$ROOT/shell.qml"
qsw_assert_contains "$WIDGET" 'readonly property real selectedTimerRowCenterY' 'TimerWidget exposes selected row center'
for needle in 'root.selectedIndex' 'timerRowsRepeater.itemAt(index)' 'timerRowsColumn.y + row.y + row.height / 2'; do
  qsw_assert_section_contains "$WIDGET" 'readonly property real selectedTimerRowCenterY' 'readonly property int visibleTimerCount' "$needle" "Selected timer center calculation: $needle"
done
qsw_assert_contains "$WIDGET" 'id: timerRowsColumn' 'Timer rows column id'
qsw_assert_contains "$WIDGET" 'root.optionsClosingRowCenterY = centerY' 'outgoing timer row center is captured before selection clears'
qsw_assert_contains "$WIDGET" 'function captureOptionsClosingAnchor()' 'TimerWidget exposes close-anchor capture'
qsw_assert_contains "$SHELL_QML" 'function timerOptionsAnchoredY()' 'TimerOptions anchor resolver exists'
qsw_assert_contains "$SHELL_QML" 'if (!hasFrozenAnchor && (!timerWidget.selectedFile || timerWidget.selectedIndex < 0))' 'missing live selection falls back only when no close anchor is frozen'
for needle in \
  'timerWidget.selectedFile' 'timerWidget.selectedIndex' 'timerWindow.offsetY' \
  'timerWidget.optionsClosingRowCenterYValid' 'timerWidget.optionsAnchorRowCenterY' 'timerWindow.surfaceScale' \
  'timerOptionsScaleHost.height' 'timerOptionsScaleHost.scale' \
  'timerOptionsOverlay.screen.height' 'Math.min' 'Math.max'; do
  qsw_assert_window_contains "$SHELL_QML" 'function timerOptionsAnchoredY()' 1200 "$needle" "TimerOptions vertical anchor: $needle"
done
for needle in 'screen: timerWindow.screen' 'x: Settings.geometry.timerOptions[0]' 'y: timerOptionsOverlay.timerOptionsAnchoredY()'; do
  qsw_assert_contains "$SHELL_QML" "$needle" "TimerOptions monitor/anchor contract: $needle"
done
qsw_assert_not_contains "$SHELL_QML" 'y: Settings.geometry.timerOptions[1]' 'TimerOptions no longer uses fixed saved Y'
qsw_assert_contains "$ROOT/js/timer/TimerOptionsSelection.js" 'function resolveAnchorRowCenterY(frozenValid, frozenCenterY, liveCenterY)' 'anchor resolver keeps frozen close geometry'
printf 'TimerOptions vertical anchor follows the selected row and remains frozen during exit: OK\n'
