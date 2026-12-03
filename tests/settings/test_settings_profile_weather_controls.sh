#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
general_profiles="$ROOT/components/settings/sections/SettingsGeneralSection.qml"
button="$ROOT/components/settings/primitives/SettingsButton.qml"
reset="$ROOT/components/settings/primitives/SettingsResetButton.qml"
weather="$ROOT/components/settings/sections/SettingsWeatherSection.qml"
general="$ROOT/components/settings/sections/SettingsInterfaceSection.qml"

qsw_assert_section_contains "$general_profiles" 'text: "Активный профиль"' 'id: profileActionFeedback' 'iconText: "\uf019"'
qsw_assert_section_contains "$general_profiles" 'text: "Активный профиль"' 'id: profileActionFeedback' 'SettingsResetButton {'
qsw_assert_section_contains "$general_profiles" 'text: "Активный профиль"' 'id: profileActionFeedback' 'tooltip: "Удалить выбранный профиль"'
qsw_assert_section_contains "$general_profiles" 'text: "Активный профиль"' 'id: profileActionFeedback' 'emphasizedHoverOnly: true'
qsw_assert_section_contains "$general_profiles" 'text: "Активный профиль"' 'id: profileActionFeedback' 'emphasizedColor: "#660000"'
qsw_assert_section_contains "$general_profiles" 'text: "Активный профиль"' 'id: profileActionFeedback' 'emphasizedHoverColor: "#aa0000"'
qsw_assert_before "$general_profiles" 'text: ""' 'iconText: "\uf019"' 'load profile button remains icon-only'
qsw_assert_before "$general_profiles" 'width: 30' 'iconText: "\uf019"' 'load profile button keeps its compact width'
qsw_assert_contains "$reset" 'enabled: root.enabled' 'reset/delete primitive forwards enabled state'
qsw_assert_contains "$button" 'property string iconText'
qsw_assert_contains "$button" 'property string iconFontFamily'
qsw_assert_contains "$general" 'Для работы блюра требуется поддержка композитора.'
qsw_assert_not_contains "$general" 'Общий радиус для всех модулей'
qsw_assert_count "$weather" 'heading: "Стрелка ветра"' 1 'one combined wind-arrow frame remains'
qsw_assert_not_contains "$weather" 'heading: "Размер стрелки ветра"'
qsw_assert_section_before "$weather" 'heading: "Стрелка ветра"' 'SettingsGroup {' 'text: "X"' 'text: "Y"' 'wind arrow controls are ordered X then Y'
qsw_assert_section_before "$weather" 'heading: "Стрелка ветра"' 'SettingsGroup {' 'text: "Y"' 'text: "Размер"' 'wind arrow controls are ordered Y then size'
qsw_assert_section_not_contains "$weather" 'heading: "Стрелка ветра"' 'SettingsGroup {' 'Глиф направления'
qsw_assert_section_not_contains "$weather" 'heading: "Стрелка ветра"' 'SettingsGroup {' 'weatherWindArrowWidthField'
qsw_assert_section_not_contains "$weather" 'heading: "Стрелка ветра"' 'SettingsGroup {' 'weatherWindArrowHeightField'
qsw_assert_section_not_contains "$weather" 'heading: "Описание погоды"' 'SettingsGroup {' 'text: "Значение"'
qsw_assert_section_contains "$weather" 'heading: "Описание погоды"' 'SettingsGroup {' 'targetProperty: "weatherDescriptionX"'
qsw_assert_section_contains "$weather" 'heading: "Описание погоды"' 'SettingsGroup {' 'targetProperty: "weatherDescriptionY"'
printf 'Settings profile buttons and weather wind-arrow layout: OK\n'
