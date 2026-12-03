#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
widget="$ROOT/components/settings/SettingsWidget.qml"; host="$ROOT/components/settings/SettingsPageHost.qml"
save_button="$ROOT/components/settings/primitives/SettingsSaveButton.qml"; registry="$ROOT/js/settings/SettingsPageRegistry.js"
modules="$ROOT/components/settings/sections/SettingsModulesSection.qml"; page_heading="$ROOT/components/settings/primitives/SettingsPageHeading.qml"
config="$ROOT/Config.qml"; defaults="$ROOT/js/settings/SettingsDefaults.js"; persist="$ROOT/js/settings/SettingsPersistence.js"
apply_visual="$ROOT/js/settings/SettingsApplySystemVisual.js"; calendar_ui="$ROOT/components/settings/sections/SettingsCalendarSection.qml"
shell="$ROOT/shell.qml"; timers="$ROOT/components/settings/sections/SettingsTimersSection.qml"; options="$ROOT/components/TimerOptions.qml"
apply_behaviour="$ROOT/js/settings/SettingsApplyBehaviour.js"; loader="$ROOT/Settings.qml"; apply_state="$ROOT/js/settings/SettingsApplyState.js"
qsw_assert_contains "$widget" 'readonly property bool quickSaveProfileAvailable:'
qsw_assert_contains "$widget" 'profileController.canSaveScope("all")'
qsw_assert_contains "$save_button" 'property string iconText: "\uf0c7"'
qsw_assert_contains "$save_button" 'iconText: root.iconText'
qsw_assert_contains "$page_heading" 'tooltip: "Сохранить всё в активный профиль"'
qsw_assert_contains "$page_heading" 'tooltip: "Сохранить изменения этого раздела в активный профиль"'
qsw_assert_contains "$page_heading" 'root.host.profileController.saveScope(root.resolvedSaveScope)'
qsw_assert_contains "$page_heading" 'root.host.profileController.saveAll()'
qsw_assert_before "$page_heading" 'tooltip: "Сохранить всё в активный профиль"' 'tooltip: root.resetTooltip' 'Save All is adjacent to reset and precedes it'
qsw_assert_contains "$modules" 'saveScope: "modules"'
qsw_assert_contains "$page_heading" 'onClicked: root.host.profileController.saveAll()'
qsw_assert_contains "$modules" 'onClicked: host.profileController.saveScope(moduleRow.moduleName === "dashboard" ? "dashboardModule" : "module", moduleRow.moduleName)'
qsw_assert_contains "$modules" 'showResetButton: true'
qsw_assert_contains "$modules" 'onResetRequested: modulesSection.settings.resetModules()'
qsw_assert_contains "$config" 'property bool calendarAlwaysVisible: false'
qsw_assert_contains "$defaults" 'calendarAlwaysVisible: false'
qsw_assert_contains "$persist" 'calendarAlwaysVisible: config.calendarAlwaysVisible'
qsw_assert_contains "$apply_visual" 'Config.calendarAlwaysVisible = !!o.calendarAlwaysVisible'
qsw_assert_contains "$calendar_ui" 'text: "Показывать календарь всегда"'
qsw_assert_contains "$calendar_ui" 'Config.calendarAlwaysVisible = checked'
qsw_assert_contains "$shell" 'shown: shell.calendarVisible || Config.calendarAlwaysVisible'
qsw_assert_contains "$shell" 'inputMaskEnabled: shell.calendarVisible || Config.calendarAlwaysVisible || calendarVisibility.running || shell.layoutEditMode'
qsw_assert_contains "$shell" 'backgroundBlurVisible: shell.calendarVisible || Config.calendarAlwaysVisible || calendarVisibility.running'
qsw_assert_contains "$registry" '{ id: "timers", saveScope: "timer", subTabs: ["Основные", "Окно окончания", "Иконки", "Разметка", "Анимации", "Опции таймера"] }'
for token in 'heading: "Анимация окна опций"' 'visible: host && host.currentPageId === "timers" && host.currentPageSubTabIndex === 5' 'Config.animationTimerOptionsVisibilityStyle' 'targetProperty: "animationTimerOptionsDuration"' 'heading: "Анимация кнопок таймера"' 'label: "Стиль появления кнопок"' 'currentPageSubTabIndex === 4' 'Config.animationTimerVisibilityStyle'; do qsw_assert_contains "$timers" "$token"; done
qsw_assert_contains "$options" 'Config.animationTimerOptionsVisibilityStyle'
qsw_assert_contains "$options" 'function onAnimationTimerOptionsVisibilityStyleChanged() { root.syncVisualState() }'
qsw_assert_not_contains "$options" 'function onAnimationTimerVisibilityStyleChanged() { root.syncVisualState() }'
qsw_assert_contains "$config" 'property string animationTimerOptionsVisibilityStyle: "fade"'
qsw_assert_contains "$defaults" 'animationTimerOptionsVisibilityStyle: "fade"'
qsw_assert_contains "$persist" 'animationTimerOptionsVisibilityStyle: config.animationTimerOptionsVisibilityStyle'
qsw_assert_contains "$persist" 'settingsSchemaVersion: SETTINGS_SCHEMA_VERSION'
qsw_assert_contains "$persist" 'var SETTINGS_SCHEMA_VERSION = 1'
qsw_assert_contains "$apply_behaviour" '"animationTimerOptionsVisibilityStyle"'
qsw_assert_contains "$apply_behaviour" 'o.animationTimerVisibilityStyle !== undefined'
qsw_assert_contains "$loader" 'schemaNeedsMigration = Number(diskObject.settingsSchemaVersion || 0) < SettingsPersistence.SETTINGS_SCHEMA_VERSION'
qsw_assert_contains "$loader" 'root.profileMigrationPending || storageFormatNeedsMigration || schemaNeedsMigration'
qsw_assert_contains "$apply_state" 'completedLegacyProfile.animationTimerOptionsVisibilityStyle = String('
qsw_assert_contains "$apply_state" 'Number(o.settingsSchemaVersion || 0) < 1'
weather="$ROOT/components/settings/sections/SettingsWeatherSection.qml"
qsw_assert_section_contains "$weather" 'heading: "Иконка текущей погоды"' 'heading: "Стрелка ветра"' 'Item { width: 210; height: 24 }'
qsw_assert_section_contains "$weather" 'heading: "Иконка текущей погоды"' 'heading: "Стрелка ветра"' 'label: "Иконка"'
qsw_assert_section_contains "$weather" 'heading: "Стрелка ветра"' 'heading: "Температура комфорта"' 'Item { width: 210; height: 30 }'
qsw_assert_section_contains "$weather" 'id: windDirectionSettingsHeader' 'MouseArea' 'width: 24'
qsw_assert_section_contains "$weather" 'id: windDirectionSettingsHeader' 'MouseArea' 'font.pixelSize: Config.settingsUiSize(17)'
qsw_assert_section_contains "$weather" 'heading: "Стрелка ветра"' 'heading: "Температура комфорта"' 'text: "X"'
qsw_assert_section_contains "$weather" 'heading: "Стрелка ветра"' 'heading: "Температура комфорта"' 'text: "Y"'
qsw_assert_section_contains "$weather" 'heading: "Стрелка ветра"' 'heading: "Температура комфорта"' 'text: "Размер"'
for token in 'label: "Показывать"' 'width: 24; height: 30; indicatorOnly: true' 'label: "Цвет обводки"' 'label: "Толщина обводки"' 'label: "Положение Y"' 'label: "Смещение X"' 'value: Config.weatherComfortY + Config.weatherComfortOffsetY' 'Config.weatherComfortOffsetY = n - baseY'; do
    qsw_assert_section_contains "$weather" 'heading: "Температура комфорта"' 'heading: "Положение элементов"' "$token"
done
qsw_assert_section_not_contains "$weather" 'heading: "Температура комфорта"' 'heading: "Положение элементов"' 'id: weatherComfortOffsetYField'
qsw_assert_contains "$weather" 'targetProperty: "weatherTempColumnWidth"'
qsw_assert_contains "$weather" 'targetProperty: "weatherMiddleBlockWidth"'
qsw_assert_contains "$weather" 'targetProperty: "weatherWindColumnWidth"'
qsw_assert_contains "$config" 'weatherTempColumnWidth'
qsw_assert_contains "$persist" 'weatherTempColumnWidth: config.weatherTempColumnWidth'
echo 'Settings quick-save, timer options subtab, always-visible calendar, and weather refinements: OK'
