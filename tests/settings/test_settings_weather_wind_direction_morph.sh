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
grep -Fq 'toGeometry: Qt.rect(0, 0, parent.width, windDirectionRowsContent.implicitHeight)' "$QML"
grep -Fq 'progress: weatherSection.windDirectionSettingsExpanded ? 1 : 0' "$QML"
grep -Fq 'animationDuration: Config.animationDuration(180, "appearance")' "$QML"
grep -Fq 'animationEasing: Config.animationEasingType("ease-out", weatherSection.windDirectionSettingsExpanded ? "enter" : "exit")' "$QML"

# All nine direction rows remain present and are no longer independently
# toggled with visible, so their parent height can animate as one unit.
for label in 'Без направления (0)' 'Север (1)' 'Северо-восток (2)' 'Восток (3)' 'Юго-восток (4)' 'Юг (5)' 'Юго-запад (6)' 'Запад (7)' 'Северо-запад (8)'; do
    grep -Fq "label: \"$label\"" "$QML"
done
source "$ROOT/tests/lib/assertions.sh"
source_file="$QML"
start='id: windDirectionRowsMorph'
end=$'\n    }\n    SettingsGroup {'
qsw_assert_section_count "$source_file" "$start" "$end" 'visible:' 1 'only MorphGeometry controls row visibility'
qsw_assert_section_count "$source_file" "$start" "$end" 'WeatherWindDirectionSettingsRow {' 9 'all nine direction rows remain animated'
printf 'Weather wind-direction editor MorphGeometry integration: OK\n'
