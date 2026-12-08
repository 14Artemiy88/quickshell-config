#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
TIME_WIDGET="$ROOT/components/TimeWidget.qml"
SHELL_QML="$ROOT/shell.qml"

qsw_assert_contains "$TIME_WIDGET" 'root.settingsToggleRequested()' \
  'right-clicking the date emits a Settings toggle request'
qsw_assert_contains "$TIME_WIDGET" 'signal settingsToggleRequested()' \
  'clock exposes a toggle-specific signal'
qsw_assert_contains "$SHELL_QML" 'onSettingsToggleRequested: shell.toggleSettings()' \
  'clock toggle signal is connected to the shell toggle action'

qsw_assert_section_contains "$SHELL_QML" 'function toggleSettings() {' 'function showDashboard() {' \
  'if (settingsVisible)' 'toggle detects an already-open Settings window'
qsw_assert_section_contains "$SHELL_QML" 'function toggleSettings() {' 'function showDashboard() {' \
  'settingsVisible = false' 'toggle closes Settings on the second request'
qsw_assert_section_contains "$SHELL_QML" 'function toggleSettings() {' 'function showDashboard() {' \
  'showSettings()' 'toggle reuses normal Settings opening and surface-switch logic'

qsw_assert_contains "$SHELL_QML" 'onSettingsRequested: shell.showSettings()' \
  'Dashboard Settings request retains open-only semantics'

echo 'PASS: clock date right-click toggles Settings open and closed'
