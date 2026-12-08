#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
PROFILES="$ROOT/components/settings/primitives/SettingsPageHeading.qml"
WIDGET="$ROOT/components/settings/SettingsWidget.qml"
WEATHER="$ROOT/components/settings/sections/SettingsWeatherSection.qml"
qsw_assert_contains "$PROFILES" 'readonly property bool canResetAll:' 'Global Total Reset reads the all-settings dirty state'
qsw_assert_contains "$PROFILES" 'actionAvailable: root.canResetAll' 'Total Reset button visibility follows the active profile diff'
qsw_assert_contains "$PROFILES" 'root.host.requestTotalResetConfirmation()' 'Total Reset always requires confirmation'
qsw_assert_contains "$WIDGET" 'Все несохранённые изменения во всех разделах будут отменены' 'Confirmation explains the full reset scope'
qsw_assert_contains "$WIDGET" 'onAccepted: root.performTotalReset()' 'Only the confirmed dialog action applies Total Reset'
qsw_assert_section_contains "$WEATHER" 'heading: "Текст текущей погоды"' 'heading: "Ширина блоков"' 'sectionLabel: "Ощущается"' 'Weather comfort text row exists in the shared editor'
qsw_assert_section_contains "$WEATHER" 'heading: "Текст текущей погоды"' 'heading: "Ширина блоков"' 'offsetYProperty: "weatherComfortOffsetY"' 'Comfort Y is the row-local text offset'
qsw_assert_section_contains "$WEATHER" 'heading: "Базовая геометрия блоков"' 'heading: "Почасовой блок"' 'targetProperty: "weatherComfortY"' 'Comfort block baseline remains separate from text offsets'
for forbidden in 'label: "Положение Y"' 'label: "Смещение X"' 'id: weatherComfortOffsetYField'; do
  qsw_assert_not_contains "$WEATHER" "$forbidden" "Obsolete comfort geometry control removed: $forbidden"
done
printf 'Profiles reset-all visibility and single effective comfort-Y control: OK\n'
