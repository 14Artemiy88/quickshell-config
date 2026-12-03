#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/WeatherNow.qml"
for needle in \
 'y: Config.weatherTempOffsetY + Math.max(0, (root.height - height) / 2 - 6) * (1 - weatherComfortMorph.normalizedProgress)' \
 'progress: weatherComfortLabel.shouldShow ? 1 : 0' \
 'readonly property bool shouldShow: Config.weatherShowComfort && comfortValue !== ""' \
 'return Number(comfort.replace(",", ".")) !== Number(air.replace(",", "."))'; do
  qsw_assert_contains "$QML" "$needle" "Weather Now vertical centering: $needle"
done
qsw_assert_contains "$ROOT/CHECK.sh" 'run_test "$ROOT/tests/weather/test_weather_now_temperature_vertical_center.sh"' 'temperature centering test is registered'
awk '
function y(offset, height, textHeight, progress) {
  return offset + ((height - textHeight) / 2 > 6 ? (height - textHeight) / 2 - 6 : 0) * (1 - progress)
}
function near(actual, expected) { return (actual - expected < 0.000001 && expected - actual < 0.000001) }
BEGIN {
  if (!near(y(3,80,55,1),3)) exit 1
  if (!near(y(3,80,55,0),9.5)) exit 1
  if (!near(y(3,80,55,.5),6.25)) exit 1
  if (!near(y(0,80,55,0),6.5)) exit 1
  print "Weather Now air-temperature vertical-centering math: 4/4 PASS"
}'
printf 'Weather Now temperature vertical centering source contract: OK\n'
