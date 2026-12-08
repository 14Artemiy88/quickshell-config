#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export QSW_TEST_ROOT="$ROOT"
QML="$ROOT/components/settings/sections/SettingsWeatherSection.qml"

# The nine-direction editor stays under its existing header and uses the
# shared geometry primitive for a clipped expand/collapse transition.
grep -Fq 'import "../../primitives"' "$QML"
grep -Fq 'id: windDirectionSettingsHeader' "$QML"
grep -Fq 'onClicked: weatherSection.windDirectionSettingsExpanded = !weatherSection.windDirectionSettingsExpanded' "$QML"
grep -Fq 'id: windDirectionRowsMorph' "$QML"
grep -Fq 'visible: weatherSection.windDirectionSettingsExpanded || normalizedProgress > 0.001' "$QML"
grep -Fq 'fromGeometry: Qt.rect(0, 0, parent.width, 0)' "$QML"
grep -Fq 'toGeometry: Qt.rect(0, 0, parent.width, windDirectionStyleEditor.implicitHeight)' "$QML"
grep -Fq 'progress: weatherSection.windDirectionSettingsExpanded ? 1 : 0' "$QML"
grep -Fq 'animationDuration: Config.animationDuration(180, "appearance")' "$QML"
grep -Fq 'animationEasing: Config.animationEasingType("ease-out", weatherSection.windDirectionSettingsExpanded ? "enter" : "exit")' "$QML"

# The direction selector remains inside the same animated container.
for label in 'Без направления (0)' 'Север (1)' 'Северо-восток (2)' 'Восток (3)' 'Юго-восток (4)' 'Юг (5)' 'Юго-запад (6)' 'Запад (7)' 'Северо-запад (8)'; do
    grep -Fq "label: \"$label\"" "$QML"
done
source "$ROOT/tests/lib/assertions.sh"
source_file="$QML"
start='id: windDirectionRowsMorph'
end=$'\n    }\n\n    SettingsGroup {\n        visible'
qsw_assert_section_count "$source_file" "$start" "$end" 'visible:' 1 'only MorphGeometry controls row visibility'
qsw_assert_section_count "$source_file" "$start" "$end" 'SettingsIconStyleEditor {' 1 'one shared wind-arrow style editor remains animated'
qsw_assert_contains "$QML" 'iconVariants: weatherSection.windDirectionIconVariants' 'nine direction rows are supplied to the shared icon editor'
ICON_EDITOR="$ROOT/components/settings/groups/SettingsIconStyleEditor.qml"
qsw_assert_contains "$ICON_EDITOR" 'delegate: SettingsIconVariantRow {' 'shared editor delegates direction rows to the variant component'
qsw_assert_contains "$ROOT/components/settings/groups/SettingsIconVariantRow.qml" 'SettingsFontField {' 'each direction keeps its independently editable Glyph font'

printf 'Weather wind-direction editor MorphGeometry integration: OK\n'
