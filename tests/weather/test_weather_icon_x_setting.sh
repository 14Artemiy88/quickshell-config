#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
SECTION="$ROOT/components/settings/sections/SettingsWeatherSection.qml"
WEATHER="$ROOT/components/WeatherNow.qml"
APPLY="$ROOT/js/settings/SettingsApplyWeather.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
source "$ROOT/tests/lib/assertions.sh"

grep -Fq 'property int weatherIconX: SettingsDefaults.value("weatherIconX")' "$CONFIG" || { echo 'Config.qml must define a compatible default X position' >&2; exit 1; }
grep -Eq 'weatherIconX:[[:space:]]*113([,[:space:]]|$)' "$DEFAULTS" || { echo 'settings defaults must include weatherIconX' >&2; exit 1; }
qsw_assert_contains "$WEATHER" 'Config.weatherIconX + root.blockOffset' 'center placement uses weatherIconX as its block origin'
qsw_assert_contains "$SECTION" 'text: "X"' 'settings exposes the X position editor'
qsw_assert_contains "$SECTION" 'targetProperty: "weatherIconX"' 'settings targets weatherIconX'
qsw_assert_contains "$SECTION" 'id: weatherIconXField' 'X field has a stable id'
qsw_assert_contains "$SECTION" 'value: Config.weatherIconX' 'X field reads current config'
qsw_assert_contains "$APPLY" '["weatherIconX", 0, 500]' 'X position has bounded validation'
qsw_assert_contains "$PERSIST" 'weatherIconX: config.weatherIconX' 'X position is persisted'
qsw_assert_contains "$RESETS" '"weatherIconSize", "weatherIconX"' 'weather reset lists include weatherIconX'
qsw_assert_count "$SECTION" 'targetProperty: "weatherIconX"' 1 'there is exactly one X position editor'
reset_count="$(grep -Foc '"weatherIconX"' "$RESETS")"
(( reset_count >= 2 )) || { printf 'both module and Weather reset paths must include weatherIconX (got %s)\n' "$reset_count" >&2; exit 1; }
qsw_assert_delimiter_balance "$SECTION" 'Weather settings QML delimiters'
printf 'Weather current-icon X position setting: OK\n'
