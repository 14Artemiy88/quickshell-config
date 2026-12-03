#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WEATHER="$ROOT/components/WeatherNow.qml"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 $'Primitives.MorphGeometry {\n                id: weatherComfortMorph' \
 'fromGeometry: Qt.rect(' \
 'toGeometry: Qt.rect(' \
 'Config.weatherComfortHeight)' \
 'anchors.fill: parent' \
 'WeatherPlaceholder {' \
 'MouseArea {'; do
 qsw_assert_contains "$WEATHER" "$needle" "Weather comfort live MorphGeometry: $needle"
done
qsw_assert_not_contains "$WEATHER" 'visible: Config.weatherShowComfort && comfortValue !== ""' 'legacy instant label visibility must remain absent'
qsw_assert_contains "$ROOT/CHECK.sh" 'run_test "$ROOT/tests/weather/test_weather_comfort_live_morph.sh"' 'weather comfort morph test is registered'
echo 'Weather comfort live MorphGeometry: OK'
