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
grep -Fq 'WeatherIcon {' "$ITEM"
grep -Fq 'Quickshell.shellDir' "$ROOT/components/WeatherIcon.qml"


source "$ROOT/tests/lib/assertions.sh"
for token in 'function tempColor(' 'function highText(' 'function lowText('; do
    qsw_assert_not_contains "$LIST" "$token" 'WeatherList must not duplicate forecast formatting logic'
done
qsw_assert_count "$ITEM" 'Text {' 3 'WeatherForecastItem owns day/high/low text nodes; icon text glyphs are removed'
qsw_assert_count "$ITEM" 'WeatherIcon {' 1 'WeatherForecastItem uses the shared monochrome SVG icon component'
qsw_assert_not_contains "$ITEM" 'Image {' 'forecast delegate no longer renders provider-specific raster icons directly'
qsw_assert_contains "$ITEM" 'DashboardCards.normalizeWeatherIconCode(root.entry && root.entry.icon)' 'forecast icon code is normalized before local path construction'
qsw_assert_contains "$ITEM" 'weatherDescription: String(root.entry && root.entry.description' 'forecast supplies description fallback for unrecognized provider icon codes'
qsw_assert_contains "$ITEM" 'readonly property int forecastIconSize:' 'hourly and daily icons share an explicit square size'
qsw_assert_contains "$ITEM" 'width: root.forecastIconSize' 'forecast SVG width uses the configured icon size'
qsw_assert_contains "$ITEM" 'height: root.forecastIconSize' 'forecast SVG height uses the configured icon size'
qsw_assert_contains "$ROOT/components/WeatherIcon.qml" 'sourceSize.height: Math.max(48, Math.round(root.height * 2))' 'SVG source is rendered at 2x icon size'
qsw_assert_delimiter_balance "$ITEM" "forecast icon QML delimiter balance"
qsw_assert_not_contains "$ITEM" 'Config.weatherHourlyIconHeight' 'forecast must not bind to a nonexistent hourly icon height'
qsw_assert_not_contains "$ITEM" 'Config.weatherDailyIconHeight' 'forecast must not bind to a nonexistent daily icon height'
qsw_assert_contains "$ITEM" 'WeatherIcon {' 'forecast uses the shared SVG component for both providers'
for name in weatherHourlyDayX weatherHourlyDayY weatherDailyDayX weatherDailyDayY weatherHourlyIconWidth weatherDailyIconWidth weatherHourlyTempX weatherHourlyTempY weatherDailyHighTempX weatherDailyHighTempY weatherDailyLowTempX weatherDailyLowTempY; do
    qsw_assert_contains "$ITEM" "$name" "WeatherForecastItem layout binding $name"
done
printf 'Weather forecast delegate extracted; hourly/daily layout and formatting bindings preserved: OK\n'
