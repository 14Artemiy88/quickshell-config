#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
APPLY="$ROOT/js/settings/SettingsApplyTimerPlayer.js"
PERSISTENCE="$ROOT/js/settings/SettingsPersistence.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
WIDGET="$ROOT/components/TimerWidget.qml"
SETTINGS="$ROOT/components/settings/sections/SettingsTimersSection.qml"
qsw_assert_contains "$CONFIG" 'property string timerElapsedFont: "LED"' 'Timer elapsed font reactive Config property'
qsw_assert_contains "$CONFIG" 'property int timerElapsedFontSize: 35' 'Timer elapsed default size'
qsw_assert_contains "$DEFAULTS" 'timerElapsedFont: "LED"' 'Timer elapsed font default'
qsw_assert_contains "$DEFAULTS" 'timerElapsedFontSize: 35' 'Timer elapsed size default'
qsw_assert_contains "$APPLY" 'o.timerElapsedFont !== undefined) Config.timerElapsedFont = String(o.timerElapsedFont)' 'Timer elapsed font restore'
qsw_assert_contains "$APPLY" '["timerElapsedFontSize", 8, 60]' 'Timer elapsed size bounds'
qsw_assert_contains "$PERSISTENCE" 'timerElapsedFont: config.timerElapsedFont' 'Timer elapsed font persistence'
qsw_assert_contains "$PERSISTENCE" 'timerElapsedFontSize: config.timerElapsedFontSize' 'Timer elapsed size persistence'
for key in timerElapsedFont timerElapsedFontSize; do
    count="$(grep -Fo "\"$key\"" "$RESETS" | wc -l)"
    [[ "$count" -ge 2 ]] || { echo "Timer elapsed reset coverage missing for $key" >&2; exit 1; }
done
qsw_assert_contains "$SETTINGS" 'heading: "Отображение времени"' 'Elapsed time settings frame'
qsw_assert_contains "$SETTINGS" 'targetProperty: "timerElapsedFont"' 'Timer elapsed font field'
qsw_assert_contains "$SETTINGS" 'targetProperty: "timerElapsedFontSize"' 'Timer elapsed size field'
qsw_assert_contains "$WIDGET" 'font.family: Config.timerElapsedFont' 'Timer countdown font setting'
qsw_assert_contains "$WIDGET" 'readonly property int elapsedTimeDisplaySize' 'Adaptive timer display helper'
qsw_assert_contains "$WIDGET" 'Config.timerElapsedFontSize' 'Adaptive timer display configured base size'
qsw_assert_contains "$WIDGET" 'root.elapsedTimeDisplaySize' 'Rendered timer uses configured display size'
