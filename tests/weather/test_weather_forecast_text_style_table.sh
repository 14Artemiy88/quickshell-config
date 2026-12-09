#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyWeather.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
SECTION="$ROOT/components/settings/sections/SettingsWeatherSection.qml"
ITEM="$ROOT/components/WeatherForecastItem.qml"

roles=(weatherHourlyDay weatherHourlyTemp weatherDailyDay weatherDailyHighTemp weatherDailyLowTemp)
for role in "${roles[@]}"; do
    font="${role}Font"
    color="${role}Color"
    qsw_assert_contains "$CONFIG" "property string $font: SettingsDefaults.value(\"$font\")" "$font reads inherited system-font default"
    qsw_assert_contains "$CONFIG" "property string $color: SettingsDefaults.value(\"$color\")" "$color reads semantic default color"
    qsw_assert_contains "$DEFAULTS" "$font: \"\"" "$font is in new profile defaults"
    qsw_assert_contains "$DEFAULTS" "$color: \"\"" "$color is in new profile defaults"
    qsw_assert_contains "$PERSIST" "$font: config.$font" "$font is captured in profile snapshots"
    qsw_assert_contains "$PERSIST" "$color: config.$color" "$color is captured in profile snapshots"
    qsw_assert_contains "$APPLY" "var weatherForecastTextRoles = [\"weatherHourlyDay\", \"weatherHourlyTemp\", \"weatherDailyDay\", \"weatherDailyHighTemp\", \"weatherDailyLowTemp\"]" "$role is covered by the profile loader role family"
    qsw_assert_contains "$SCHEMA" "var weatherForecastTextRoles = [\"weatherHourlyDay\", \"weatherHourlyTemp\", \"weatherDailyDay\", \"weatherDailyHighTemp\", \"weatherDailyLowTemp\"]" "$role is covered by profile schema normalization"
    qsw_assert_contains "$RESETS" "\"$font\"" "$font participates in Weather Reset"
    qsw_assert_contains "$RESETS" "\"$color\"" "$color participates in Weather Reset"
    if [[ "$role" == weatherHourly* ]]; then scopePrefix="weatherHourly"; else scopePrefix="weatherDaily"; fi
    qsw_assert_contains "$SCOPES" "prefixes: [\"$scopePrefix\"]" "$role participates in weather subtab dirty tracking"
done

for coordinate in weatherHourlyDayX weatherHourlyTempX weatherDailyDayX; do
    qsw_assert_contains "$CONFIG" "property int $coordinate: SettingsDefaults.value(\"$coordinate\")" "$coordinate reads its independent neutral default"
    qsw_assert_contains "$DEFAULTS" "$coordinate: 0" "$coordinate has a neutral profile default"
    qsw_assert_contains "$PERSIST" "$coordinate: config.$coordinate" "$coordinate is captured in profile snapshots"
    qsw_assert_contains "$APPLY" "[\"$coordinate\", -100, 100]" "$coordinate is clamped on profile load"
    qsw_assert_contains "$SCHEMA" "[\"$coordinate\", -100, 100]" "$coordinate is normalized in profiles"
    qsw_assert_contains "$RESETS" "\"$coordinate\"" "$coordinate is restored by Weather Reset"
done

qsw_assert_contains "$SECTION" 'heading: "Текст почасового прогноза"' 'hourly forecast has a dedicated text table'
qsw_assert_contains "$SECTION" 'heading: "Текст дневного прогноза"' 'daily forecast has a dedicated text table'
qsw_assert_count "$SECTION" 'heading: "Текст почасового прогноза"' 1 'one hourly forecast text group exists'
qsw_assert_count "$SECTION" 'heading: "Текст дневного прогноза"' 1 'one daily forecast text group exists'
qsw_assert_count "$SECTION" 'SettingsTextStyleEditor {' 14 'seven Weather Now rows, five forecast rows, and two placeholder rows use the shared editor'
qsw_assert_count "$SECTION" 'showColumnHeaders: true' 4 'each text table has exactly one header row'
qsw_assert_contains "$SECTION" 'fontFamilyProperty: "weatherHourlyDayFont"; fontSizeProperty: "weatherHourlyDayFontSize"' 'hourly time row uses its own font and size'
qsw_assert_contains "$SECTION" 'colorProperty: "weatherHourlyDayColor"; offsetXProperty: "weatherHourlyDayX"; offsetYProperty: "weatherHourlyDayY"' 'hourly time row exposes color/X/Y'
qsw_assert_contains "$SECTION" 'fontFamilyProperty: "weatherHourlyTempFont"; fontSizeProperty: "weatherHourlyTempFontSize"' 'hourly temperature row uses its own font and size'
qsw_assert_contains "$SECTION" 'fontFamilyProperty: "weatherDailyDayFont"; fontSizeProperty: "weatherDailyDayFontSize"' 'daily day row uses its own font and size'
qsw_assert_contains "$SECTION" 'fontFamilyProperty: "weatherDailyHighTempFont"; fontSizeProperty: "weatherDailyHighTempFontSize"' 'daily high temperature row uses its own font and size'
qsw_assert_contains "$SECTION" 'fontFamilyProperty: "weatherDailyLowTempFont"; fontSizeProperty: "weatherDailyLowTempFontSize"' 'daily low temperature row uses its own font and size'
qsw_assert_contains "$SECTION" 'heading: "Почасовой блок"' 'hour count and icon geometry remain in their own group'
qsw_assert_contains "$SECTION" 'heading: "Дневной прогноз"' 'day count and icon geometry remain in their own group'
qsw_assert_not_contains "$SECTION" 'label: "Время"' 'old standalone hourly typography row is removed'
qsw_assert_not_contains "$SECTION" 'label: "Дневная температура"' 'old standalone daily high typography row is removed'
qsw_assert_not_contains "$SECTION" 'label: "Ночная температура"' 'old standalone daily low typography row is removed'

qsw_assert_contains "$ITEM" 'Config.weatherHourlyDayX' 'hourly day X is applied to the day text'
qsw_assert_contains "$ITEM" 'Config.weatherHourlyTempX' 'hourly temperature X is applied to the temperature geometry'
qsw_assert_contains "$ITEM" 'Config.weatherDailyDayX' 'daily day X is applied to the day text'
qsw_assert_contains "$ITEM" '(root.hourly ? Config.weatherHourlyDayFont : Config.weatherDailyDayFont) || Config.font' 'hourly day uses its configured font with system fallback'
qsw_assert_contains "$ITEM" 'Config.weatherDailyLowTempFont || Config.font' 'daily low temperature uses its configured font with system fallback'
qsw_assert_contains "$ITEM" 'root.tempColor(root.highNumber(root.entry))' 'unoverridden forecast high temperature keeps its dynamic temperature color'
qsw_assert_contains "$ITEM" 'root.tempColor(root.lowNumber(root.entry))' 'unoverridden forecast low temperature keeps its dynamic temperature color'
qsw_assert_contains "$ITEM" 'effectiveHighTemperatureX: Math.round(Config.weatherDailyHighTempX * root.presentationScale)' 'daily high-temperature offset adapts without discarding user X'
qsw_assert_contains "$ITEM" 'effectiveLowTemperatureX: Math.round(Config.weatherDailyLowTempX * root.presentationScale)' 'daily low-temperature offset adapts without discarding user X'

qsw_assert_delimiter_balance "$SECTION" 'Weather settings QML delimiter balance'
qsw_assert_delimiter_balance "$ITEM" 'Weather forecast QML delimiter balance'
printf 'Weather hourly/daily forecast text roles use shared five-field editor and profile contract: OK\n'
