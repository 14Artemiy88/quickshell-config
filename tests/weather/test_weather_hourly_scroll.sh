#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LIST="$ROOT/components/WeatherList.qml"
CHECK="$ROOT/CHECK.sh"
test -f "$LIST"

grep -Fq 'property int temporaryHourlyCount: -1' "$LIST"
grep -Fq 'property int availableHourlyCount: 12' "$LIST"
grep -Fq 'Config.weatherHourlyCount' "$LIST"
grep -Fq 'function adjustHourlyCount(direction)' "$LIST"
grep -Fq 'wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.pixelDelta.y' "$LIST"
grep -Fq 'root.adjustHourlyCount(delta > 0 ? 1 : -1)' "$LIST"
grep -Fq 'temporaryHourlyCount = next === Config.weatherHourlyCount ? -1 : next' "$LIST"
grep -Fq 'function onWeatherHourlyCountChanged()' "$LIST"
grep -Fq 'acceptedButtons: Qt.NoButton' "$LIST"
grep -Fq 'visible: root.hourly' "$LIST"
grep -Fq 'test_weather_hourly_scroll.sh' "$CHECK"


source "$ROOT/tests/lib/assertions.sh"
qsw_assert_not_contains "$LIST" 'Config.weatherHourlyCount =' 'hourly wheel handling must not mutate persisted Config'
qsw_assert_contains "$LIST" 'next === Config.weatherHourlyCount ? -1 : next' 'returning to configured count clears temporary override'
qsw_assert_contains "$LIST" 'Math.min(12, Math.max(1, future.length))' 'hourly scroll is bounded by available data and maximum count'
qsw_assert_delimiter_balance "$LIST" 'Weather hourly scroll QML delimiter balance'
qsw_assert_contains "$CHECK" 'test_weather_hourly_scroll.sh' 'weather hourly scroll test is registered'
printf 'Weather hourly scroll transient state, limits, persistence isolation and QML structure: OK\n'
