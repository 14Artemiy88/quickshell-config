#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

source "$ROOT/tests/lib/assertions.sh"
config="$ROOT/Config.qml"; defaults="$ROOT/js/settings/SettingsDefaults.js"; persistence="$ROOT/js/settings/SettingsPersistence.js"
apply_weather="$ROOT/js/settings/SettingsApplyWeather.js"; resets="$ROOT/js/settings/SettingsResets.js"; ui="$ROOT/components/settings/sections/SettingsWeatherSection.qml"
for pair in \
 "$config|property string weatherComfortOutlineColor: SettingsDefaults.value(\"weatherComfortOutlineColor\")|outline color config" \
 "$config|property int weatherComfortOutlineWidth: SettingsDefaults.value(\"weatherComfortOutlineWidth\")|outline width config" \
 "$defaults|weatherComfortOutlineColor: \"#000000\"|outline color default" \
 "$defaults|weatherComfortOutlineWidth: 1|outline width default" \
 "$persistence|weatherComfortOutlineColor: String(config.weatherComfortOutlineColor)|outline color persistence" \
 "$persistence|weatherComfortOutlineWidth: config.weatherComfortOutlineWidth|outline width persistence" \
 "$apply_weather|[\"weatherComfortOutlineWidth\", 0, 4]|outline width bounds" \
 "$apply_weather|Config.weatherComfortOutlineColor = comfortOutlineColor|outline color apply" \
 "$resets|\"weatherComfortOutlineColor\", \"weatherComfortOutlineWidth\"|outline reset fields" \
 "$ui|label: \"Цвет обводки\"|outline color label" \
 "$ui|targetProperty: \"weatherComfortOutlineColor\"|outline color field" \
 "$ui|label: \"Толщина обводки\"|outline width label" \
 "$ui|targetProperty: \"weatherComfortOutlineWidth\"|outline width field" \
 "$ui|minimum: 0; maximum: 4|outline width range"; do
 IFS='|' read -r file needle label <<< "$pair"; qsw_assert_contains "$file" "$needle" "$label"
done
echo 'Weather comfort outline settings/profile/reset wiring: OK'
