#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSISTENCE="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyWeather.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SERVICE="$ROOT/services/Weather.qml"
SECTION="$ROOT/components/settings/sections/SettingsWeatherSection.qml"
NOW="$ROOT/components/WeatherNow.qml"
LIST="$ROOT/components/WeatherList.qml"
ITEM="$ROOT/components/WeatherForecastItem.qml"
ICON="$ROOT/components/WeatherIcon.qml"
DASHBOARD="$ROOT/components/Dashboard.qml"

for key in weatherProvider weatherFallbackLatitude weatherFallbackLongitude; do
    grep -Fq "$key" "$DEFAULTS" || { echo "missing default: $key" >&2; exit 1; }
    grep -Fq "$key" "$CONFIG" || { echo "missing Config property: $key" >&2; exit 1; }
    grep -Fq "$key" "$PERSISTENCE" || { echo "missing profile snapshot field: $key" >&2; exit 1; }
    grep -Fq "$key" "$APPLY" || { echo "missing profile apply normalization: $key" >&2; exit 1; }
    grep -Fq "$key" "$SCHEMA" || { echo "missing profile schema normalization: $key" >&2; exit 1; }
done

grep -Fq 'weatherProvider: "gismeteo"' "$DEFAULTS" || { echo 'existing installations must retain Gismeteo by default' >&2; exit 1; }
for token in 'heading: "Источник данных"' '["Gismeteo", "Open-Meteo", "Автоматически"]' 'settingsSearchId: "weather-provider"' 'Config.weatherProvider = ["gismeteo", "openmeteo", "auto"][index]' 'heading: "Координаты Open-Meteo"' 'targetProperty: "weatherFallbackLatitude"' 'targetProperty: "weatherFallbackLongitude"' 'Config.weatherProvider !== "openmeteo"'; do
    grep -Fq "$token" "$SECTION" || { echo "missing provider settings UI contract: $token" >&2; exit 1; }
done

for token in 'function weatherProviderMode()' 'function fallbackCoordinatesValid()' 'function gismeteoTokenReady()' 'function weatherProviderReady()' 'function providerSignature()' 'options = ["--provider", mode]' 'function onWeatherProviderChanged()'; do
    grep -Fq "$token" "$SERVICE" || { echo "missing weather service provider contract: $token" >&2; exit 1; }
done
for mode in gismeteo openmeteo auto; do
    grep -Fq "$mode)" "$ROOT/scripts/weather" || { echo "missing CLI provider mode: $mode" >&2; exit 1; }
done
grep -Fq -- '--provider' "$ROOT/scripts/weather" || { echo 'missing CLI provider option' >&2; exit 1; }
grep -Fq 'weather_openmeteo_fetch_into' "$ROOT/scripts/weather" "$ROOT/scripts/weather.d/openmeteo.sh" || { echo 'missing Open-Meteo fetch helper' >&2; exit 1; }

grep -Fq 'weatherProvider: String(config.weatherProvider || "gismeteo")' "$PERSISTENCE" || { echo 'provider choice is not captured by Settings persistence' >&2; exit 1; }
grep -Fq 'var SETTINGS_SCHEMA_VERSION = 7' "$PERSISTENCE" || { echo 'settings schema must be bumped for provider selection' >&2; exit 1; }
grep -Fq 'delete p.weatherFallbackEnabled' "$SCHEMA" || { echo 'obsolete fallback boolean must be removed after compatibility migration' >&2; exit 1; }
for key in 'weatherProvider' 'weatherFallbackLatitude' 'weatherFallbackLongitude'; do
    grep -Fq "$key" "$RESETS" || { echo "Weather page Reset does not restore $key" >&2; exit 1; }
done

for file in "$NOW" "$LIST" "$DASHBOARD"; do
    grep -Fq 'WeatherAttributionLink {' "$file" || { echo "missing compact Open-Meteo attribution link in $file" >&2; exit 1; }
    if grep -Fq 'Источник: Open-Meteo' "$file"; then echo "visible provider caption remains in $file" >&2; exit 1; fi
done
grep -Fq 'https://open-meteo.com/en/license' "$ROOT/components/WeatherAttributionLink.qml" || { echo 'compact attribution link must point to Open-Meteo license information' >&2; exit 1; }
grep -Fq 'CC BY 4.0' "$ROOT/components/WeatherAttributionLink.qml" || { echo 'compact attribution tooltip must identify the data license' >&2; exit 1; }

for token in 'WeatherIcon {' 'iconCode: root.normalizedIconCode' 'weatherDescription:'; do
    grep -Fq "$token" "$NOW" || { echo "Weather Now is missing shared monochrome icon binding: $token" >&2; exit 1; }
done
for token in 'WeatherIcon {' 'iconCode: root.iconCode' 'weatherDescription:'; do
    grep -Fq "$token" "$ITEM" || { echo "forecast is missing shared monochrome icon binding: $token" >&2; exit 1; }
done
grep -Fq 'weatherIconCode: modelData.id === "weather"' "$DASHBOARD" || { echo 'Dashboard model cards do not receive semantic weather icon codes' >&2; exit 1; }
grep -Fq 'weatherIconCode: horizontalLeadSlot.modelData.id === "weather"' "$DASHBOARD" || { echo 'Dashboard wide lead card does not receive semantic weather icon codes' >&2; exit 1; }
qsw_assert_count "$DASHBOARD" 'WeatherIcon {' 2 'compact and expanded Dashboard slots use the shared monochrome icon component'
for token in 'import QtQuick.Effects' 'MultiEffect {' 'colorization: 1.0' 'colorizationColor: root.tintColor' 'DashboardCards.weatherIconSvgSource(' 'sourceSize.width:' 'sourceSize.height:'; do
    grep -Fq "$token" "$ICON" || { echo "shared WeatherIcon is missing $token" >&2; exit 1; }
done
node - "$ROOT/js/dashboard/DashboardCards.js" <<'NODE'
const fs = require('node:fs');
const vm = require('node:vm');
const source = fs.readFileSync(process.argv[2], 'utf8').replace(/^\.pragma library\s*/m, '');
const api = {};
vm.runInNewContext(source, api, { filename: 'DashboardCards.js' });
const expected = {
  'wmo-0': 'clear-day', 'wmo-1': 'partly-cloudy-day', 'wmo-2': 'partly-cloudy-day',
  'wmo-3': 'cloudy', 'wmo-45': 'fog', 'wmo-51': 'drizzle', 'wmo-61': 'rain',
  'wmo-66': 'freezing-rain', 'wmo-71': 'snow', 'wmo-85': 'snow-showers',
  'wmo-95': 'thunderstorm', 'wmo-99': 'thunderstorm-hail',
  'd_0': 'clear-day', 'n_0': 'clear-night', 'd_1': 'partly-cloudy-day',
  'n_1': 'partly-cloudy-night', 'd_2': 'partly-cloudy-day', 'n_2': 'cloudy', 'n_3': 'cloudy', 'd_3': 'cloudy', 'n_4': 'fog', 'd_61': 'rain'
};
for (const [code, asset] of Object.entries(expected)) {
  if (api.weatherIconAssetName(code, '') !== asset)
    throw new Error(`${code}: expected ${asset}, got ${api.weatherIconAssetName(code, '')}`);
}
if (api.weatherIconAssetName('gismeteo-new-code', 'Сильный снегопад') !== 'snow')
  throw new Error('unknown Gismeteo codes must fall back through the description');
if (api.weatherIconSvgSource('wmo-2', '/shell', '') !== '/shell/assets/weather/monochrome/partly-cloudy-day.svg')
  throw new Error('Open-Meteo SVG path is incorrect');
if (api.weatherIconSvgSource('d_2', '/shell', '') !== '/shell/assets/weather/monochrome/partly-cloudy-day.svg')
  throw new Error('Gismeteo SVG path is not shared');
if (api.weatherIconSvgSource('../d_2', '/shell', '') !== '')
  throw new Error('unsafe icon code was accepted');
console.log('Provider-neutral monochrome weather icon mapping: PASS');
NODE
qsw_assert_delimiter_balance "$ICON" 'shared WeatherIcon QML delimiters'
ASSET_DIR="$ROOT/assets/weather/monochrome"
for asset in clear-day clear-night partly-cloudy-day partly-cloudy-night cloudy fog drizzle rain freezing-rain snow snow-showers thunderstorm thunderstorm-hail; do
    svg="$ASSET_DIR/$asset.svg"
    [[ -s "$svg" ]] || { echo "missing monochrome weather SVG asset: $asset" >&2; exit 1; }
    grep -Fq 'viewBox="0 0 96 96"' "$svg" || { echo "invalid viewBox in weather SVG: $asset" >&2; exit 1; }
    grep -Fq 'stroke="#ffffff"' "$svg" || { echo "weather SVG is not a white monochrome mask: $asset" >&2; exit 1; }
done
[[ "$(find "$ASSET_DIR" -maxdepth 1 -type f -name '*.svg' | wc -l | tr -d ' ')" == 13 ]] || { echo 'monochrome weather icon asset set must contain exactly 13 SVGs' >&2; exit 1; }

qsw_assert_delimiter_balance "$SECTION" 'Weather provider settings QML delimiters'
qsw_assert_delimiter_balance "$ROOT/components/WeatherAttributionLink.qml" 'Weather attribution link QML delimiters'
qsw_assert_delimiter_balance "$SERVICE" 'Weather service QML delimiters'
qsw_assert_delimiter_balance "$NOW" 'Weather Now attribution QML delimiters'
qsw_assert_delimiter_balance "$LIST" 'Weather list attribution QML delimiters'
qsw_assert_delimiter_balance "$ITEM" 'Weather forecast glyph QML delimiters'
qsw_assert_delimiter_balance "$DASHBOARD" 'Dashboard attribution QML delimiters'

qsw_assert_count "$ROOT/CHECK.sh" 'run_test "$ROOT/tests/weather/test_weather_fallback_settings_contract.sh"' 1 'provider settings contract is registered once'
qsw_assert_count "$ROOT/CHECK.sh" 'run_test "$ROOT/tests/weather/test_weather_openmeteo_fallback.sh"' 1 'provider selection contract is registered once'
echo 'Weather source selection, profile persistence, strict provider modes, auto failover and attribution contracts: OK'
