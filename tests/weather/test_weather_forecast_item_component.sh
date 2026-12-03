#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LIST="$ROOT/components/WeatherList.qml"
ITEM="$ROOT/components/WeatherForecastItem.qml"
test -f "$LIST"
test -f "$ITEM"

grep -Fq 'delegate: Item {' "$LIST"
grep -Fq 'entry: (root.hourly ? root.availableEntries[index] : root.displayEntries[index]) || ({})' "$LIST"
grep -Fq 'WeatherForecastItem {' "$LIST"
grep -Fq 'model: root.hourly ? Math.min(12, root.availableEntries.length) : root.displayEntries.length' "$LIST"
grep -Fq 'hourly: root.hourly' "$LIST"
grep -Fq 'days: root.days' "$LIST"
grep -Fq 'WeatherPlaceholder {' "$LIST"

grep -Fq 'property var entry: ({})' "$ITEM"
grep -Fq 'property bool hourly: true' "$ITEM"
grep -Fq 'Config.weatherHourlyDayY' "$ITEM"
grep -Fq 'Config.weatherDailyDayY' "$ITEM"
grep -Fq 'Config.weatherHourlyIconWidth' "$ITEM"
grep -Fq 'Config.weatherDailyIconWidth' "$ITEM"
grep -Fq 'Config.weatherHourlyTempFontSize' "$ITEM"
grep -Fq 'Config.weatherDailyHighTempFontSize' "$ITEM"
grep -Fq 'progress: root.hasLowTemperature ? 1 : 0' "$ITEM"
grep -Fq 'readonly property bool hasLowTemperature' "$ITEM"
grep -Fq 'Config.tempHot' "$ITEM"
grep -Fq 'Config.tempFreezing' "$ITEM"
grep -Fq 'Quickshell.shellDir' "$ITEM"


source "$ROOT/tests/lib/assertions.sh"
qsw_assert_delimiter_balance "$LIST" 'WeatherList QML delimiter balance'
qsw_assert_delimiter_balance "$ITEM" 'WeatherForecastItem QML delimiter balance'
for token in 'function tempColor(' 'function highText(' 'function lowText('; do
    qsw_assert_not_contains "$LIST" "$token" 'WeatherList must not duplicate forecast formatting logic'
done
qsw_assert_count "$ITEM" 'Text {' 4 'WeatherForecastItem owns four text nodes'
qsw_assert_count "$ITEM" 'Image {' 1 'WeatherForecastItem owns one forecast icon image'
qsw_assert_contains "$ITEM" 'DashboardCards.normalizeWeatherIconCode(root.entry && root.entry.icon)' 'forecast icon code is normalized before local path construction'
qsw_assert_contains "$ITEM" 'forecastIconImage.status !== Image.Ready' 'forecast icon fallback handles loading/failure'
qsw_assert_contains "$ITEM" 'text: "☁"' 'cloud fallback remains'
for name in weatherHourlyDayY weatherDailyDayY weatherHourlyIconWidth weatherDailyIconWidth weatherHourlyTempY weatherDailyHighTempY weatherDailyLowTempY; do
    qsw_assert_contains "$ITEM" "$name" "WeatherForecastItem layout binding $name"
done
printf 'Weather forecast delegate extracted; hourly/daily layout and formatting bindings preserved: OK\n'
