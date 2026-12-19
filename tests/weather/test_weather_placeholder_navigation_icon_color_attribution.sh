#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

LIST="$ROOT/components/WeatherList.qml"
NOW="$ROOT/components/WeatherNow.qml"
ICON="$ROOT/components/WeatherIcon.qml"
DASHBOARD="$ROOT/components/Dashboard.qml"
SHELL="$ROOT/shell.qml"
WIDGET="$ROOT/components/settings/SettingsWidget.qml"
SECTION="$ROOT/components/settings/sections/SettingsWeatherSection.qml"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
APPLY="$ROOT/js/settings/SettingsApplyWeather.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SUBTABS="$ROOT/js/settings/SettingsSubTabScopes.js"

# The placeholder action is propagated from the hourly/daily cards to shell.
qsw_assert_contains "$LIST" 'signal settingsRequested()' 'Forecast list exposes the settings action'
qsw_assert_contains "$LIST" 'onSettingsRequested: root.settingsRequested()' 'Forecast placeholder forwards its settings request'
qsw_assert_count "$LIST" 'function entriesUseOpenMeteo(values)' 1 'Forecast list defines its provider attribution predicate exactly once'
qsw_assert_count "$SHELL" 'settingsWidget.openWeatherSettings()' 3 'Weather Now, hourly and daily all route to Weather settings'
qsw_assert_contains "$SHELL" 'id: weatherHourlyWindow' 'Hourly surface exists'
qsw_assert_contains "$SHELL" 'id: weatherDailyWindow' 'Daily surface exists'
qsw_assert_contains "$WIDGET" 'root.currentPageId = "weather"' 'Settings shortcut selects Weather page'
qsw_assert_contains "$WIDGET" 'root.currentPageSubTabIndex = 0' 'Settings shortcut selects the General subtab with provider coordinates'
qsw_assert_contains "$WIDGET" 'root.resetSettingsPageScroll()' 'Settings shortcut resets to the top of the selected subtab'
qsw_assert_contains "$SECTION" 'heading: "Координаты Open-Meteo"' 'Target subtab contains Open-Meteo coordinates'
qsw_assert_contains "$SECTION" 'host.currentPageSubTabIndex === 0' 'Coordinates belong to Weather General subtab'

# Provider attribution is intentionally a tiny linked info marker, not a visible footer caption.
for file in "$NOW" "$LIST" "$DASHBOARD"; do
    qsw_assert_contains "$file" 'WeatherAttributionLink {' 'Weather surface uses the compact Open-Meteo attribution link'
    qsw_assert_not_contains "$file" 'Источник: Open-Meteo' 'Weather surface has no provider signature caption'
    qsw_assert_not_contains "$file" 'лицензия CC BY 4.0' 'Weather surface has no visible license footer caption'
done
qsw_assert_contains "$ROOT/components/WeatherAttributionLink.qml" 'Weather data by Open-Meteo.com' 'Compact attribution link provides source credit'
qsw_assert_contains "$ROOT/components/WeatherAttributionLink.qml" 'CC BY 4.0' 'Compact attribution link identifies the data license'
qsw_assert_contains "$ROOT/components/WeatherAttributionLink.qml" 'https://open-meteo.com/en/license' 'Compact attribution link opens provider license information'
qsw_assert_contains "$ROOT/components/WeatherAttributionLink.qml" 'font.pixelSize: Config.uiFontSize(8)' 'Attribution marker follows the global font scale'
qsw_assert_contains "$ROOT/components/WeatherAttributionLink.qml" 'opacity: attributionMouse.containsMouse || attributionMouse.activeFocus ? 1.0 : 0.38' 'Attribution marker stays subdued until hover or keyboard focus'
qsw_assert_contains "$ROOT/components/WeatherAttributionLink.qml" 'implicitWidth: available ? 12 : 0' 'Compact marker preserves the 12px pointer target'
qsw_assert_contains "$ROOT/components/WeatherAttributionLink.qml" 'delay: 450' 'Attribution tooltip does not appear during brief pointer passes'
qsw_assert_contains "$ROOT/components/WeatherAttributionLink.qml" 'Accessible.description:' 'Attribution remains discoverable to assistive technology'
qsw_assert_contains "$NOW" $'x: Math.max(0, root.width - width - 2)\n            y: 1' 'Weather Now attribution uses the same top-right corner and offsets as hourly/daily forecasts'
qsw_assert_contains "$LIST" $'x: Math.max(0, root.width - width - 2)\n        y: 1' 'Hourly/daily attribution stays in the shared top-right position'

# WeatherIcon owns the theme fallback centrally; provider and UI callers must not override it.
qsw_assert_contains "$ICON" 'Config.weatherIconColor' 'Shared SVG icon component reads the custom weather icon color'
qsw_assert_contains "$ICON" ': Config.accent' 'Empty custom color follows the theme accent'
for file in "$NOW" "$ROOT/components/WeatherForecastItem.qml" "$DASHBOARD"; do
    if grep -Fq 'tintColor: Config.accent' "$file"; then
        echo "hard-coded theme tint still overrides the Weather icon setting in $file" >&2
        exit 1
    fi
done
qsw_assert_contains "$SECTION" 'heading: "Цвет погодных иконок"' 'Shared weather icon color setting is visible'
qsw_assert_contains "$SECTION" 'heading: "Цвет погодных иконок"' 'Shared weather icon color control remains available in Weather General'
qsw_assert_count "$SECTION" 'heading: "Цвет погодных иконок"' 1 'There is one shared weather icon color control'
qsw_assert_contains "$SECTION" 'text: "Следовать цвету темы"' 'Theme-following mode exists'
qsw_assert_contains "$SECTION" 'targetProperty: "weatherIconColor"' 'Custom color writes Config property'
qsw_assert_contains "$SECTION" 'settingsSearchId: "weather-icon-color"' 'Color control participates in Settings search'
qsw_assert_contains "$CONFIG" 'property string weatherIconColor: SettingsDefaults.value("weatherIconColor")' 'Config owns the setting'
qsw_assert_contains "$DEFAULTS" 'weatherIconColor: ""' 'Default uses the theme accent'
qsw_assert_contains "$APPLY" 'o.weatherIconColor !== undefined' 'Profile application validates the icon color'
qsw_assert_contains "$SCHEMA" 'p.weatherIconColor !== undefined' 'Profile schema normalizes the icon color'
qsw_assert_contains "$PERSIST" 'weatherIconColor: config.weatherIconColor' 'Profile snapshot persists the icon color'
qsw_assert_contains "$RESETS" '"weatherIconColor"' 'Weather Reset restores the icon color'
qsw_assert_contains "$SUBTABS" 'weatherManualRefreshCooldownSeconds", "weatherIconColor"' 'Icon color belongs to Weather > Общие save scope'
qsw_assert_contains "$SUBTABS" 'exclude: ["weatherIconColor"]' 'Icon color is excluded from Weather > Сейчас save scope'
qsw_assert_contains "$PERSIST" 'var SETTINGS_SCHEMA_VERSION = 7' 'Settings schema includes the new persisted icon color'

for file in "$LIST" "$NOW" "$ICON" "$WIDGET" "$SECTION" "$SHELL" "$ROOT/components/WeatherAttributionLink.qml"; do
    qsw_assert_delimiter_balance "$file" "QML delimiter balance: $(basename "$file")"
done
printf 'Weather placeholder navigation, compact Open-Meteo credit and General-tab shared icon color settings: OK\n'
