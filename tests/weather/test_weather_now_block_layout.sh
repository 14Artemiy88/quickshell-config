#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
APPLY="$ROOT/js/settings/SettingsApplyWeather.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
WIDGET="$ROOT/js/settings/SettingsSubTabScopes.js"
NAVIGATION="$ROOT/components/settings/SettingsNavigationController.qml"
SECTION="$ROOT/components/settings/sections/SettingsWeatherSection.qml"
WEATHER="$ROOT/components/WeatherNow.qml"
for pair in \
  'weatherWindColumnY|0' 'weatherPressureX|0' 'weatherDescriptionX|0' \
  'weatherDescriptionWidth|135' 'weatherMiddleBlockWidth|55' \
  'weatherLeftBlockAlignment|"center"' 'weatherMiddleBlockAlignment|"center"' \
  'weatherRightBlockAlignment|"right"' 'weatherIconPlacement|"center"'; do
    IFS='|' read -r key value <<< "$pair"
    grep -Eq "property (int|string) $key: SettingsDefaults.value\(\"$key\"\)" "$CONFIG" || { echo "Config missing centralized default for $key" >&2; exit 1; }
    grep -Eq "^[[:space:]]*$key:[[:space:]]*$value([,[:space:]]|$)" "$DEFAULTS" || { echo "Defaults missing $key" >&2; exit 1; }
    qsw_assert_contains "$PERSIST" "$key: config.$key" "Snapshot field $key"
    qsw_assert_contains "$RESETS" "\"$key\"" "Reset field $key"
done
for pair in 'weatherWindColumnY|-100|100' 'weatherPressureX|-100|300' 'weatherDescriptionX|-300|300' 'weatherDescriptionWidth|20|400' 'weatherMiddleBlockWidth|16|180'; do
    IFS='|' read -r key low high <<< "$pair"
    qsw_assert_contains "$APPLY" "[\"$key\", $low, $high]" "Bounds for $key"
done
for key in weatherLeftBlockAlignment weatherMiddleBlockAlignment weatherRightBlockAlignment; do
    qsw_assert_contains "$APPLY" "$key" "$key normalization"
done
qsw_assert_contains "$APPLY" '["left", "center", "right"]' 'Horizontal alignment choices'
qsw_assert_contains "$APPLY" '["left", "center", "off"]' 'Weather icon placement choices'
for heading in 'Ширина блоков' 'Выравнивание блоков' 'Иконка текущей погоды' 'Текст текущей погоды' 'Ширина описания' 'Базовая геометрия блоков'; do
    qsw_assert_contains "$SECTION" "heading: \"$heading\"" "Weather settings frame $heading"
done
for key in weatherTempColumnWidth weatherMiddleBlockWidth weatherWindColumnWidth weatherLeftBlockAlignment weatherMiddleBlockAlignment weatherRightBlockAlignment weatherIconPlacement; do
    qsw_assert_contains "$SECTION" "$key" "Weather settings control $key"
done
qsw_assert_contains "$SECTION" 'fontFamilyProperty: "weatherNowDescriptionFont"' 'Weather description font uses shared text editor'
qsw_assert_contains "$SECTION" 'offsetXProperty: "weatherDescriptionX"' 'Weather description X is a text offset'
qsw_assert_contains "$SECTION" 'offsetYProperty: "weatherDescriptionY"' 'Weather description Y is a text offset'
qsw_assert_contains "$WEATHER" 'Config.weatherIconPlacement !== "off"' 'Weather icon visibility'
qsw_assert_contains "$WEATHER" 'Config.weatherIconPlacement === "left"' 'Weather icon left placement'
qsw_assert_contains "$WEATHER" 'root.textAlignment(Config.weatherLeftBlockAlignment)' 'Left alignment binding'
qsw_assert_contains "$WEATHER" 'root.textAlignment(Config.weatherRightBlockAlignment)' 'Right alignment binding'
qsw_assert_contains "$WEATHER" 'Qt.rect(Config.weatherWindColumnX, Config.weatherWindColumnY, Config.weatherWindColumnWidth, root.height)' 'Wind column position'
qsw_assert_contains "$WEATHER" 'x: Config.weatherPressureX' 'Pressure x position'
qsw_assert_contains "$WEATHER" 'x: Config.weatherDescriptionX' 'Description x position'
qsw_assert_contains "$WEATHER" 'width: Config.weatherDescriptionWidth' 'Description width'
qsw_assert_contains "$WEATHER" 'wrapMode: Text.NoWrap' 'Description no-wrap'
qsw_assert_contains "$WEATHER" 'elide: Text.ElideNone' 'Description non-eliding'
qsw_assert_contains "$WEATHER" 'clip: false' 'Description overflow'
qsw_assert_contains "$WIDGET" 'weatherMiddleBlockWidth' 'Weather width dirty detection'
qsw_assert_contains "$WIDGET" 'weatherDescription' 'Weather description dirty detection'
qsw_assert_contains "$NAVIGATION" 'return SettingsSubTabScopes.changeSpec(pageId, sub)' 'Settings navigation delegates to shared dirty selectors'
qsw_assert_contains "$WIDGET" 'weatherDescription' 'Weather description dirty detection'
