#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SECTION="$ROOT/components/settings/sections/SettingsWeatherSection.qml"
EDITOR="$ROOT/components/settings/groups/SettingsIconStyleEditor.qml"
VARIANT_ROW="$ROOT/components/settings/groups/SettingsIconVariantRow.qml"
for token in 'property bool windDirectionSettingsExpanded: false' 'id: windDirectionSettingsHeader' 'cursorShape: Qt.PointingHandCursor' 'onClicked: weatherSection.windDirectionSettingsExpanded = !weatherSection.windDirectionSettingsExpanded' 'text: "Иконки направлений ветра"' 'heading: "Иконка текущей погоды"' 'SettingsIconStyleEditor {' 'visible: weatherSection.windDirectionSettingsExpanded || normalizedProgress > 0.001' 'progress: weatherSection.windDirectionSettingsExpanded ? 1 : 0' 'iconVariants: weatherSection.windDirectionIconVariants' 'heading: "Базовая геометрия блоков"' 'heading: "Ширина блоков"' 'heading: "Выравнивание блоков"' 'heading: "Текст текущей погоды"' 'heading: "Ширина описания"' 'weatherDescriptionWidth'; do qsw_assert_contains "$SECTION" "$token"; done
for token in 'text: "X"' 'text: "Y"' 'text: "Размер"' 'text: "Glyph"' 'text: "Цвет"' 'text: "Вкл."' 'SettingsIconVariantRow {'; do qsw_assert_contains "$EDITOR" "$token"; done
qsw_assert_contains "$VARIANT_ROW" 'SettingsFontField {'
qsw_assert_not_contains "$SECTION" 'windDirectionEditorIndex'
qsw_assert_not_contains "$SECTION" 'windDirectionVariantCombo'
qsw_assert_not_contains "$SECTION" 'Иконки и шрифты направления ветра'
qsw_assert_before "$SECTION" 'text: "Иконки направлений ветра"' 'heading: "Иконка текущей погоды"'
qsw_assert_not_contains "$SECTION" '9 направлений · нажмите'
qsw_assert_count "$SECTION" 'SettingsIconStyleEditor {' 1
qsw_assert_count "$SECTION" 'iconProperty: \"weatherWind' 0
qsw_assert_ancestor_object_count "$SECTION" 'MorphGeometry {' 'id: windDirectionRowsMorph' 'SettingsIconStyleEditor {' 1
qsw_assert_ancestor_object_contains "$SECTION" 'MorphGeometry {' 'id: windDirectionRowsMorph' 'visible: weatherSection.windDirectionSettingsExpanded || normalizedProgress > 0.001'
qsw_assert_ancestor_object_contains "$SECTION" 'MorphGeometry {' 'id: windDirectionRowsMorph' 'progress: weatherSection.windDirectionSettingsExpanded ? 1 : 0'
qsw_assert_not_contains "$SECTION" 'text: "Зазор X"'
qsw_assert_not_contains "$SECTION" 'text: "Смещение Y"'
qsw_assert_not_contains "$SECTION" 'id: weatherWindGapField'
qsw_assert_not_contains "$SECTION" 'id: weatherArrowYField'
qsw_assert_count "$SECTION" 'id: weatherIconYField' 1
qsw_assert_count "$SECTION" 'id: weatherIconSizeField' 1
qsw_assert_count "$SECTION" 'targetProperty: "weatherWindColumnX"' 1
# Portable awk replacement for the former Python Counter: each editor target must be unique.
awk '
    {
        rest = $0
        while (match(rest, /targetProperty:[[:space:]]*"[^"]+"/)) {
            token = substr(rest, RSTART, RLENGTH)
            sub(/^[^\"]*\"/, "", token)
            sub(/\"$/, "", token)
            if (token in seen) { printf "duplicate targetProperty %s at line %d (first line %d)\n", token, NR, seen[token] > "/dev/stderr"; failed = 1 }
            else seen[token] = NR
            rest = substr(rest, RSTART + RLENGTH)
        }
    }
    END { exit failed ? 1 : 0 }
' "$SECTION"
qsw_assert_delimiter_balance "$SECTION"
echo 'Weather settings cleanup (collapsible wind glyphs, grouped icon geometry, no duplicate editors): OK'
