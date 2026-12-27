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
qsw_assert_contains "$registry" '{ id: "bar", saveScope: "bar", subTabs: ["Общие", "Приложения", "Раскладка", "Обновления", "Gmail", "Лоток"] }'
qsw_assert_contains "$page_heading" 'onClicked: root.host.profileController.saveAll()'
qsw_assert_contains "$modules" 'onClicked: host.profileController.saveScope("moduleRow", moduleRow.moduleName)'
qsw_assert_contains "$modules" 'showResetButton: true'
qsw_assert_contains "$modules" 'modulesSection.settings.resetModules()'
qsw_assert_contains "$config" 'property bool calendarAlwaysVisible: SettingsDefaults.value("calendarAlwaysVisible")'
qsw_assert_contains "$defaults" 'calendarAlwaysVisible: false'
qsw_assert_contains "$persist" 'calendarAlwaysVisible: config.calendarAlwaysVisible'
qsw_assert_contains "$apply_visual" 'Config.calendarAlwaysVisible = !!o.calendarAlwaysVisible'
qsw_assert_contains "$calendar_ui" 'text: "Показывать календарь всегда"'
qsw_assert_contains "$calendar_ui" 'Config.calendarAlwaysVisible = checked'
qsw_assert_contains "$shell" 'shown: Config.calendarAlwaysVisible || shell.calendarVisible || shell.layoutEditMode'
qsw_assert_contains "$shell" 'inputMaskEnabled: Config.calendarAlwaysVisible || shell.calendarVisible || calendarVisibility.running || shell.layoutEditMode'
qsw_assert_contains "$shell" 'backgroundBlurVisible: Config.calendarAlwaysVisible || shell.calendarVisible || calendarVisibility.running || shell.layoutEditMode'
qsw_assert_contains "$registry" '{ id: "timers", saveScope: "timer", subTabs: ["Основные", "Окно окончания", "Иконки", "Разметка", "Анимации", "Опции таймера", "Расписание"] }'
qsw_assert_contains "$timers" 'visible: root.host && root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 6'
qsw_assert_contains "$timers" 'SettingsTimerScheduleSection {'
for token in 'heading: "Анимация окна опций"' 'visible: host && host.currentPageId === "timers" && host.currentPageSubTabIndex === 5' 'Config.animationTimerOptionsVisibilityStyle' 'targetProperty: "animationTimerOptionsDuration"' 'heading: "Анимация кнопок таймера"' 'label: "Стиль появления кнопок"' 'currentPageSubTabIndex === 4' 'Config.animationTimerVisibilityStyle'; do qsw_assert_contains "$timers" "$token"; done
qsw_assert_contains "$options" 'Config.animationTimerOptionsVisibilityStyle'
qsw_assert_contains "$options" 'function onAnimationTimerOptionsVisibilityStyleChanged() { root.syncVisualState() }'
qsw_assert_not_contains "$options" 'function onAnimationTimerVisibilityStyleChanged() { root.syncVisualState() }'
qsw_assert_contains "$config" 'property string animationTimerOptionsVisibilityStyle: SettingsDefaults.value("animationTimerOptionsVisibilityStyle")'
qsw_assert_contains "$defaults" 'animationTimerOptionsVisibilityStyle: "fade"'
qsw_assert_contains "$persist" 'animationTimerOptionsVisibilityStyle: config.animationTimerOptionsVisibilityStyle'
qsw_assert_contains "$persist" 'settingsSchemaVersion: SETTINGS_SCHEMA_VERSION'
qsw_assert_contains "$persist" 'var SETTINGS_SCHEMA_VERSION = 9'
qsw_assert_contains "$apply_behaviour" '"animationTimerOptionsVisibilityStyle"'
qsw_assert_contains "$apply_behaviour" 'o.animationTimerVisibilityStyle !== undefined'
qsw_assert_contains "$loader" 'schemaNeedsMigration = Number(diskObject.settingsSchemaVersion || 0) < SettingsPersistence.SETTINGS_SCHEMA_VERSION'
qsw_assert_contains "$loader" 'root.profileMigrationPending || storageFormatNeedsMigration || schemaNeedsMigration'
qsw_assert_contains "$apply_state" 'completedLegacyProfile.animationTimerOptionsVisibilityStyle = String('
qsw_assert_contains "$apply_state" 'Number(o.settingsSchemaVersion || 0) < 1'
weather="$ROOT/components/settings/sections/SettingsWeatherSection.qml"
qsw_assert_section_contains "$weather" 'heading: "Иконка текущей погоды"' 'heading: "Температура комфорта"' 'label: "Иконка"'
qsw_assert_section_contains "$weather" 'id: windDirectionSettingsHeader' 'heading: "Шрифт по умолчанию"' 'sizeProperty: "weatherArrowSize"'
qsw_assert_section_contains "$weather" 'id: windDirectionSettingsHeader' 'heading: "Шрифт по умолчанию"' 'colorProperty: "weatherArrowColor"'
qsw_assert_section_contains "$weather" 'id: windDirectionSettingsHeader' 'heading: "Шрифт по умолчанию"' 'offsetXProperty: "weatherArrowOffsetX"'
qsw_assert_section_contains "$weather" 'id: windDirectionSettingsHeader' 'heading: "Шрифт по умолчанию"' 'offsetYProperty: "weatherArrowYOffset"'
qsw_assert_section_contains "$weather" 'id: windDirectionSettingsHeader' 'heading: "Шрифт по умолчанию"' 'enabledProperty: "weatherArrowEnabled"'
qsw_assert_section_contains "$weather" 'id: windDirectionSettingsHeader' 'MouseArea' 'width: 24'
qsw_assert_section_contains "$weather" 'id: windDirectionSettingsHeader' 'MouseArea' 'font.pixelSize: Config.settingsUiSize(17)'

for token in 'label: "Показывать"' 'width: 24; height: 30; indicatorOnly: true' 'label: "Цвет обводки"' 'label: "Толщина обводки"'; do
    qsw_assert_section_contains "$weather" 'heading: "Температура комфорта"' 'heading: "Базовая геометрия блоков"' "$token"
done
qsw_assert_section_not_contains "$weather" 'heading: "Температура комфорта"' 'heading: "Базовая геометрия блоков"' 'id: weatherComfortOffsetYField'
qsw_assert_section_contains "$weather" 'heading: "Текст текущей погоды"' 'heading: "Ширина блоков"' 'sectionLabel: "Ощущается"'
qsw_assert_section_contains "$weather" 'heading: "Текст текущей погоды"' 'heading: "Ширина блоков"' 'offsetXProperty: "weatherComfortOffsetX"'
qsw_assert_section_contains "$weather" 'heading: "Базовая геометрия блоков"' 'heading: "Почасовой блок"' 'targetProperty: "weatherComfortY"'
qsw_assert_contains "$weather" 'targetProperty: "weatherTempColumnWidth"'
qsw_assert_contains "$weather" 'targetProperty: "weatherMiddleBlockWidth"'
qsw_assert_contains "$weather" 'targetProperty: "weatherWindColumnWidth"'
qsw_assert_contains "$config" 'weatherTempColumnWidth'
qsw_assert_contains "$persist" 'weatherTempColumnWidth: config.weatherTempColumnWidth'
echo 'Settings quick-save, timer options subtab, always-visible calendar, and weather refinements: OK'
