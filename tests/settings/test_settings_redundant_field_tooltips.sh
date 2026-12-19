#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
MODULES="$ROOT/components/settings/sections/SettingsModulesSection.qml"
WINDOW="$ROOT/components/settings/sections/SettingsWindowSection.qml"
TIMERS="$ROOT/components/settings/sections/SettingsTimersSection.qml"
CHECK="$ROOT/CHECK.sh"

# Modules already has visible column headings, so field-name-only tips must not
# repeat X/Y/Width/Height or the Frame/Background/Blur headings.
qsw_assert_contains "$MODULES" 'model: ["X", "Y", "Width", "Height"]' 'module geometry column labels remain visible'
qsw_assert_section_contains "$MODULES" 'function geometryTooltip(moduleName, index)' 'function dashboardTargetScreen()' 'return ""' 'ordinary module geometry fields do not generate a redundant hover label'
qsw_assert_contains "$MODULES" 'SettingsToolTip {' 'geometry explanations use the shared Settings tooltip primitive'
qsw_assert_contains "$MODULES" 'modulesSection.geometryTooltip(moduleRow.moduleName, index)' 'only non-empty explanatory geometry tips may appear'
qsw_assert_contains "$MODULES" 'Ширина окна уведомлений (280–600)' 'useful Notifications range explanation remains available'
qsw_assert_contains "$MODULES" 'Высота панели; 0 — автоматически' 'useful Dashboard auto-height explanation remains available'
qsw_assert_not_contains "$MODULES" 'ToolTip.text: ["X", "Y"][index]' 'Launcher coordinates do not repeat visible X/Y headings'
qsw_assert_not_contains "$MODULES" 'ToolTip.text: "Блюр:' 'module Blur tooltip does not repeat its column heading'
qsw_assert_not_contains "$MODULES" 'ToolTip.text: "Рамка лаунчера"' 'Launcher frame tooltip does not repeat its column heading'
qsw_assert_not_contains "$MODULES" 'ToolTip.text: "Фон лаунчера"' 'Launcher background tooltip does not repeat its column heading'
qsw_assert_not_contains "$MODULES" 'ToolTip.text: "Блюр лаунчера"' 'Launcher blur tooltip does not repeat its column heading'

# Window geometry is labeled above the fields; timer presets are labeled by
# their containing group and row, so their single-word hover tips are redundant.
qsw_assert_contains "$WINDOW" 'model: ["X", "Y", "Width", "Height"]' 'settings-window geometry headings remain visible'
qsw_assert_not_contains "$WINDOW" 'ToolTip.text: ["X", "Y", "Width", "Height"][fieldIndex]' 'settings-window geometry no longer shows duplicate field names'
qsw_assert_contains "$TIMERS" 'text: "Минуты кнопок таймера"' 'timer preset group retains its visible title'
qsw_assert_not_contains "$TIMERS" 'ToolTip.text: "Минуты"' 'timer preset fields no longer repeat the visible unit label'

# Keep functional action tips. Smart Editing is raised slightly without
# changing the previous horizontal content inset.
qsw_assert_contains "$MODULES" 'tooltip: "Сохранить параметры строки Лаунчер"' 'action-button tooltip remains available'
qsw_assert_contains "$MODULES" 'tooltip: "Сбросить параметры строки лаунчера"' 'reset-button tooltip remains available'
qsw_assert_contains "$MODULES" $'padding: 4\n        contentSpacing: 6\n        settingsSearchSubTabIndex: 0\n\n                    Row {\n                        x: 4\n                        width: parent.width - 8' 'Smart Editing group reduces only its vertical inset while preserving horizontal alignment'
qsw_assert_section_contains "$MODULES" 'id: layoutEditButton' 'onClicked: host.layoutEditRequested()' 'text: "УМНОЕ РЕДАКТИРОВАНИЕ"' 'Smart Editing button remains in its own action row'
qsw_assert_count "$CHECK" 'run_test "$ROOT/tests/settings/test_settings_redundant_field_tooltips.sh"' 1 'field tooltip cleanup test is registered exactly once'

qsw_assert_delimiter_balance "$MODULES" 'Modules settings QML delimiters'
qsw_assert_delimiter_balance "$WINDOW" 'Window settings QML delimiters'
qsw_assert_delimiter_balance "$TIMERS" 'Timer settings QML delimiters'
echo 'settings duplicate field-tooltip cleanup and Smart Editing spacing: OK'
