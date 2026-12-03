#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WEATHER="$ROOT/components/WeatherNow.qml"
SECTION="$ROOT/components/settings/sections/SettingsWeatherSection.qml"
ROW="$ROOT/components/settings/sections/WeatherWindDirectionSettingsRow.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
CONFIG="$ROOT/Config.qml"
APPLY="$ROOT/js/settings/SettingsApplyWeather.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
for file in "$WEATHER" "$SECTION" "$ROW" "$DEFAULTS" "$CONFIG" "$APPLY" "$PERSIST" "$RESETS"; do test -f "$file"; done


source "$ROOT/tests/lib/assertions.sh"
directions=(
  'Calm|Без направления (0)' 'N|Север (1)' 'NE|Северо-восток (2)'
  'E|Восток (3)' 'SE|Юго-восток (4)' 'S|Юг (5)'
  'SW|Юго-запад (6)' 'W|Запад (7)' 'NW|Северо-запад (8)'
)
for entry in "${directions[@]}"; do
    key=${entry%%|*}; label=${entry#*|}
    for kind in Icon Font; do
        prop="weatherWind${key}${kind}"
        qsw_assert_contains "$CONFIG" "property string $prop:" "Config defines $prop"
        qsw_assert_contains "$DEFAULTS" "$prop:" "defaults define $prop"
        qsw_assert_contains "$PERSIST" "$prop: config.$prop" "persistence stores $prop"
        qsw_assert_contains "$RESETS" "\"$prop\"" "reset includes $prop"
        qsw_assert_contains "$APPLY" "\"$key\"" "profile apply loop includes $key"
    done
    qsw_assert_contains "$WEATHER" 'windDirectionKey' "weather renderer resolves $key direction"
    qsw_assert_contains "$SECTION" "$label" "settings show $label"
    qsw_assert_contains "$SECTION" "Config.weatherWind${key}Icon" "settings expose $key icon"
    qsw_assert_contains "$SECTION" "Config.weatherWind${key}Font" "settings expose $key font"
done
qsw_assert_count "$SECTION" 'WeatherWindDirectionSettingsRow {' 9 'nine configurable wind direction rows remain'
qsw_assert_contains "$WEATHER" 'function windIcon(scale)' 'weather icon resolver exists'
qsw_assert_contains "$WEATHER" 'function windFont(scale)' 'weather font resolver exists'
qsw_assert_not_contains "$WEATHER" 'rotation:' 'wind glyphs are not rotated'
qsw_assert_not_contains "$WEATHER" 'windAngle' 'wind angle rotation path is absent'
qsw_assert_contains "$WEATHER" 'font.family: root.windFont(root.weather.wind?.direction?.scale_8)' 'rendered glyph uses selected direction font'
qsw_assert_contains "$WEATHER" 'text: root.windIcon(root.weather.wind?.direction?.scale_8)' 'rendered glyph uses selected direction icon'
qsw_assert_contains "$ROW" 'signal iconEdited(string value)' 'row emits icon changes'
qsw_assert_contains "$ROW" 'signal fontEdited(string value)' 'row emits font changes'
qsw_assert_contains "$ROW" 'onIconValueChanged' 'row tracks icon value changes'
qsw_assert_contains "$ROW" 'SettingsFontField {' 'row uses shared font field'
qsw_assert_contains "$ROW" 'value: root.fontValue' 'row previews selected font'
qsw_assert_contains "$ROW" 'font.family: root.fontValue || Config.font' 'row falls back to system font'
qsw_assert_contains "$ROW" 'root.fontEdited(value)' 'row emits font updates and reset'
for file in "$WEATHER" "$SECTION" "$ROW" "$DEFAULTS" "$CONFIG" "$APPLY" "$PERSIST" "$RESETS"; do
    qsw_assert_delimiter_balance "$file" 'Weather wind direction source delimiter balance'
done
printf 'Weather wind direction glyphs, font settings, persistence, profiles and non-rotating rendering: OK\n'
