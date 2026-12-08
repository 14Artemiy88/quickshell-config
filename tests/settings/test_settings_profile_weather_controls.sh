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
ICON_EDITOR="$ROOT/components/settings/groups/SettingsIconStyleEditor.qml"
qsw_assert_contains "$weather" 'iconVariants: weatherSection.windDirectionIconVariants' 'weather directions use the shared icon-variant editor'
qsw_assert_contains "$weather" 'sizeProperty: "weatherArrowSize"' 'wind arrow size stays shared across directions'
qsw_assert_contains "$weather" 'colorProperty: "weatherArrowColor"' 'wind arrow color stays shared across directions'
qsw_assert_contains "$ICON_EDITOR" 'text: "Glyph"' 'shared icon editor exposes the Glyph column'
qsw_assert_before "$ICON_EDITOR" 'text: "Glyph"' 'text: "Размер"' 'wind arrow Glyph precedes shared size controls'
qsw_assert_before "$ICON_EDITOR" 'text: "Размер"' 'text: "Цвет"' 'wind arrow size precedes color'
qsw_assert_before "$ICON_EDITOR" 'text: "Цвет"' 'text: "X"' 'wind arrow color precedes X'
qsw_assert_before "$ICON_EDITOR" 'text: "X"' 'text: "Y"' 'wind arrow X precedes Y'
qsw_assert_before "$ICON_EDITOR" 'text: "Y"' 'text: "Вкл."' 'wind arrow Y precedes visibility'
qsw_assert_section_not_contains "$weather" 'heading: "Стрелка ветра"' 'heading: "Шрифт по умолчанию"' 'weatherWindGapField'
qsw_assert_section_not_contains "$weather" 'heading: "Стрелка ветра"' 'heading: "Шрифт по умолчанию"' 'weatherWindArrowWidthField'
qsw_assert_section_not_contains "$weather" 'heading: "Стрелка ветра"' 'heading: "Шрифт по умолчанию"' 'weatherWindArrowHeightField'
qsw_assert_section_not_contains "$weather" 'heading: "Ширина описания"' 'SettingsGroup {' 'targetProperty: "weatherDescriptionX"'
qsw_assert_section_not_contains "$weather" 'heading: "Ширина описания"' 'SettingsGroup {' 'targetProperty: "weatherDescriptionY"'
qsw_assert_section_contains "$weather" 'heading: "Текст текущей погоды"' 'heading: "Ширина блоков"' 'fontFamilyProperty: "weatherNowDescriptionFont"'
qsw_assert_section_contains "$weather" 'heading: "Текст текущей погоды"' 'heading: "Ширина блоков"' 'offsetXProperty: "weatherDescriptionX"'
qsw_assert_section_contains "$weather" 'heading: "Текст текущей погоды"' 'heading: "Ширина блоков"' 'offsetYProperty: "weatherDescriptionY"'
printf 'Settings profile buttons and weather wind-arrow layout: OK\n'
