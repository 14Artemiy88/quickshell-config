#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WEATHER="$ROOT/components/WeatherPlaceholder.qml"
BUTTON="$ROOT/components/primitives/StyledTextButton.qml"
SECTION="$ROOT/components/settings/sections/SettingsWeatherSection.qml"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyWeather.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
CHECK="$ROOT/CHECK.sh"
source "$ROOT/tests/lib/assertions.sh"

for file in "$WEATHER" "$BUTTON" "$SECTION" "$CONFIG" "$DEFAULTS" "$PERSIST" "$APPLY" "$SCHEMA" "$RESETS" "$SCOPES"; do
    test -f "$file"
done

for role in Message Button; do
    for suffix in Font FontSize Color X Y; do
        key="weatherPlaceholder${role}${suffix}"
        qsw_assert_contains "$CONFIG" "$key" "Config declares $key"
        qsw_assert_contains "$DEFAULTS" "$key:" "defaultConfig captures $key"
        qsw_assert_contains "$PERSIST" "$key: config.$key" "profile snapshot persists $key"
        qsw_assert_contains "$RESETS" "\"$key\"" "weather reset restores $key"
    done
done

qsw_assert_contains "$SECTION" 'heading: "Текст состояния погоды"' 'placeholder text group is visible in Weather settings'
qsw_assert_contains "$SECTION" 'fontFamilyProperty: "weatherPlaceholderMessageFont"' 'message uses shared editor'
qsw_assert_contains "$SECTION" 'fontFamilyProperty: "weatherPlaceholderButtonFont"' 'button caption uses shared editor'
qsw_assert_contains "$SECTION" 'offsetXProperty: "weatherPlaceholderButtonX"; offsetYProperty: "weatherPlaceholderButtonY"' 'button exposes text-only coordinates'
qsw_assert_contains "$WEATHER" 'font.family: Config.resolveFontFamily(Config.weatherPlaceholderMessageFont || Config.font)' 'message preserves system font fallback'
qsw_assert_contains "$WEATHER" 'transform: Translate { x: Config.weatherPlaceholderMessageX; y: Config.weatherPlaceholderMessageY }' 'message X/Y affect only its text'
qsw_assert_contains "$WEATHER" 'textOffsetX: Config.weatherPlaceholderButtonX' 'button caption X is passed to shared button'
qsw_assert_contains "$WEATHER" 'textOffsetY: Config.weatherPlaceholderButtonY' 'button caption Y is passed to shared button'
qsw_assert_contains "$WEATHER" 'textFontPixelSize: Config.weatherPlaceholderButtonFontSize' 'button size is passed unscaled to shared primitive'
qsw_assert_contains "$BUTTON" 'property real textOffsetX: 0' 'shared button keeps neutral default X'
qsw_assert_contains "$BUTTON" 'property real textOffsetY: 0' 'shared button keeps neutral default Y'
qsw_assert_contains "$BUTTON" 'transform: Translate { x: root.textOffsetX; y: root.textOffsetY }' 'button offsets translate text without moving button surface'
qsw_assert_contains "$APPLY" 'var weatherPlaceholderRoles = ["weatherPlaceholderMessage", "weatherPlaceholderButton"]' 'profile loader validates both roles'
qsw_assert_contains "$SCHEMA" 'var weatherPlaceholderTextRoles = ["weatherPlaceholderMessage", "weatherPlaceholderButton"]' 'profile normalizer validates both roles'
qsw_assert_contains "$SCOPES" '"weatherPlaceholder"' 'Weather subtab dirty scope includes placeholder roles'
qsw_assert_contains "$CHECK" 'test_weather_placeholder_text_style_table.sh' 'new regression test is registered'

qsw_assert_delimiter_balance "$WEATHER" 'WeatherPlaceholder QML delimiter balance'
qsw_assert_delimiter_balance "$BUTTON" 'StyledTextButton QML delimiter balance'
qsw_assert_delimiter_balance "$SECTION" 'SettingsWeatherSection QML delimiter balance'
echo 'Weather placeholder message and action caption share the five-field text editor: OK'
