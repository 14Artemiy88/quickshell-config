#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LIST="$ROOT/components/WeatherList.qml"
ITEM="$ROOT/components/WeatherForecastItem.qml"
CHECK="$ROOT/CHECK.sh"
test -f "$LIST" && test -f "$ITEM"

grep -Fq 'model: root.hourly ? Math.min(12, root.availableEntries.length) : root.displayEntries.length' "$LIST"
grep -Fq 'readonly property bool slotActive: !root.hourly || index < root.itemCount' "$LIST"
grep -Fq 'width: forecastSlotMorph.geometryWidth' "$LIST"
grep -Fq 'toGeometry: Qt.rect(0, 0, forecastSlot.animatedTargetWidth, parent.height)' "$LIST"
grep -Fq 'progress: forecastSlot.slotActive ? 1 : 0' "$LIST"
grep -Fq 'animationPhase: forecastSlot.slotActive ? "enter" : "exit"' "$LIST"
grep -Fq 'root.hourlyMorphPhase = root.itemCount > root.previousHourlyItemCount ? "enter" : "exit"' "$LIST"
grep -Fq 'easing.bezierCurve: Config.animationBezierCurve(Config.animationWeatherMorphProfile, root.hourlyMorphPhase)' "$LIST"
grep -Fq 'entry: (root.hourly ? root.availableEntries[index] : root.displayEntries[index]) || ({})' "$LIST"
grep -Fq 'acceptedButtons: Qt.NoButton' "$LIST"
grep -Fq 'root.adjustHourlyCount(delta > 0 ? 1 : -1)' "$LIST"
grep -Fq 'test_weather_hourly_morph.sh' "$CHECK"

source "$ROOT/tests/lib/assertions.sh"
listing="$LIST"; item="$ITEM"
qsw_assert_contains "$listing" 'availableEntries = future' 'outgoing delegates retain source entries'
qsw_assert_not_contains "$listing" 'Config.weatherHourlyCount =' 'wheel transition must not persist temporary count'
qsw_assert_contains "$listing" 'WeatherForecastItem {' 'forecast item remains in listing'
qsw_assert_contains "$listing" 'Keep WeatherForecastItem and its WeatherIcon outside MorphGeometry' 'shared SVG rendering contract comment'
qsw_assert_contains "$item" 'WeatherIcon {' 'forecast item keeps shared monochrome SVG icon outside MorphGeometry'
echo 'Weather hourly MorphGeometry add/remove, retained entry data and shared SVG rendering path: OK'

echo 'Weather hourly MorphGeometry test: OK'
