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
WEATHER="$ROOT/components/WeatherNow.qml"
EDITOR="$ROOT/components/settings/groups/SettingsTextStyleEditor.qml"

roles=(Temperature Comfort WindSpeed WindUnit Pressure PressureUnit Description)
for role in "${roles[@]}"; do
    font="weatherNow${role}Font"
    color="weatherNow${role}Color"
    qsw_assert_contains "$CONFIG" "property string $font: SettingsDefaults.value(\"$font\")" "$font has an inherited Config default"
    qsw_assert_contains "$CONFIG" "property string $color: SettingsDefaults.value(\"$color\")" "$color defaults to the role's original dynamic color"
    qsw_assert_contains "$DEFAULTS" "$font: \"\"" "$font is present in new profile defaults"
    qsw_assert_contains "$DEFAULTS" "$color: \"\"" "$color is present in new profile defaults"
    qsw_assert_contains "$PERSIST" "$font: config.$font" "$font is captured in profile snapshots"
    qsw_assert_contains "$PERSIST" "$color: config.$color" "$color is captured in profile snapshots"
    qsw_assert_contains "$RESETS" "\"$font\"" "$font is restored by Weather Reset"
    qsw_assert_contains "$RESETS" "\"$color\"" "$color is restored by Weather Reset"
done

qsw_assert_contains "$CONFIG" 'property int weatherNowPressureTextY: SettingsDefaults.value("weatherNowPressureTextY")' 'pressure value has an independent local Y adjustment'
qsw_assert_contains "$DEFAULTS" 'weatherNowPressureTextY: 0' 'pressure Y has a neutral profile default'
qsw_assert_contains "$PERSIST" 'weatherNowPressureTextY: config.weatherNowPressureTextY' 'pressure Y is persisted'
qsw_assert_contains "$APPLY" '["weatherNowPressureTextY", -100, 100]' 'pressure Y is clamped when a profile is loaded'
qsw_assert_contains "$SCHEMA" 'p.weatherNowPressureTextY' 'pressure Y is normalized in full and sparse profiles'
qsw_assert_contains "$RESETS" '"weatherNowPressureTextY"' 'pressure Y participates in Weather Reset'

qsw_assert_contains "$SECTION" 'import "../groups"' 'Weather settings import the shared text table components'
qsw_assert_contains "$SECTION" 'heading: "Текст текущей погоды"' 'Weather Now uses one semantic shared text group'
qsw_assert_count "$SECTION" 'SettingsTextStyleEditor {' 14 'seven Weather Now roles, five forecast roles, and two placeholder roles share the common editor'
qsw_assert_count "$SECTION" 'showColumnHeaders: true' 4 'each Weather text table renders one header row'
qsw_assert_contains "$SECTION" 'heading: "Шрифт по умолчанию"' 'legacy weatherFont remains an explicit fallback control'
qsw_assert_contains "$SECTION" 'heading: "Базовая геометрия блоков"' 'container/block geometry remains separate from text offsets'
qsw_assert_not_contains "$SECTION" 'heading: "Оформление давления"' 'old pressure font-size-only controls are removed'
qsw_assert_not_contains "$SECTION" 'heading: "Описание погоды"' 'old standalone description typography controls are removed'

# Five-field table bindings per semantic Weather Now text role.
while IFS='|' read -r role label size x y fallback; do
    [[ -n "$role" ]] || continue
    qsw_assert_contains "$SECTION" "sectionLabel: \"$label\"" "$role has a visible text-table row"
    qsw_assert_contains "$SECTION" "fontFamilyProperty: \"weatherNow${role}Font\"" "$role exposes Font"
    qsw_assert_contains "$SECTION" "fontSizeProperty: \"$size\"" "$role exposes Size"
    qsw_assert_contains "$SECTION" "colorProperty: \"weatherNow${role}Color\"" "$role exposes Color"
    qsw_assert_contains "$SECTION" "offsetXProperty: \"$x\"" "$role exposes X"
    qsw_assert_contains "$SECTION" "offsetYProperty: \"$y\"" "$role exposes Y"
done <<'EOF'
Temperature|Температура|weatherTempFontSize|weatherTempOffsetX|weatherTempOffsetY|currentWeather
Comfort|Ощущается|weatherComfortFontSize|weatherComfortOffsetX|weatherComfortOffsetY|textMuted
WindSpeed|Скорость ветра|weatherWindSpeedFontSize|weatherWindSpeedX|weatherWindSpeedY|text
WindUnit|Единица ветра|weatherWindUnitFontSize|weatherWindUnitX|weatherWindUnitY|text
Pressure|Давление|weatherPressureFontSize|weatherPressureX|weatherNowPressureTextY|text
PressureUnit|Единица давления|weatherPressureUnitFontSize|weatherPressureUnitX|weatherPressureUnitY|text
Description|Описание|weatherDescriptionFontSize|weatherDescriptionX|weatherDescriptionY|text
EOF

for role in Temperature Comfort WindSpeed WindUnit Pressure PressureUnit Description; do
    qsw_assert_contains "$APPLY" 'weatherTextRoles = ["Temperature", "Comfort", "WindSpeed", "WindUnit", "Pressure", "PressureUnit", "Description"]' 'profile loader sanitizes the complete Weather Now role family'
    qsw_assert_contains "$SCHEMA" 'weatherNowTextRoles = ["Temperature", "Comfort", "WindSpeed", "WindUnit", "Pressure", "PressureUnit", "Description"]' 'profile schema normalizes the complete Weather Now role family'
    qsw_assert_contains "$SCOPES" "weatherNow${role}" "$role overrides participate in Weather dirty tracking"
done

qsw_assert_contains "$WEATHER" 'Config.weatherNowTemperatureFont || Config.weatherFont || Config.ledFont' 'air temperature preserves old weatherFont and LED fallback'
qsw_assert_contains "$WEATHER" 'Config.weatherNowComfortFont || Config.weatherFont || Config.ledFont' 'comfort temperature preserves old weatherFont and LED fallback'
qsw_assert_contains "$WEATHER" 'Config.weatherNowWindSpeedFont || Config.weatherFont || Config.ledFont' 'wind speed preserves old weatherFont fallback'
qsw_assert_contains "$WEATHER" 'Config.weatherNowPressureFont || Config.weatherFont || Config.ledFont' 'pressure preserves old weatherFont fallback'
qsw_assert_contains "$WEATHER" 'Config.weatherNowDescriptionFont || Config.weatherFont || Config.ledFont' 'description now has an explicit font family while preserving fallback'
qsw_assert_contains "$WEATHER" 'Config.weatherNowTemperatureColor : Config.currentWeather' 'temperature retains its dynamic temperature color unless overridden'
qsw_assert_contains "$WEATHER" 'Config.weatherNowComfortColor : Config.textMuted' 'comfort retains its muted fallback color unless overridden'
qsw_assert_contains "$WEATHER" 'Config.weatherNowWindSpeedColor : Config.text' 'wind text retains its original fallback color unless overridden'
qsw_assert_contains "$WEATHER" 'Config.weatherNowDescriptionColor : Config.text' 'description retains its original fallback color unless overridden'
qsw_assert_contains "$WEATHER" 'y: Config.weatherNowPressureTextY' 'pressure Y adjustment moves only its value text'

for file in "$SECTION" "$WEATHER"; do
    qsw_assert_delimiter_balance "$file" "Weather Now typography QML delimiter balance: $(basename "$file")"
done

printf 'Weather Now seven-role five-field text table, profile contract, and runtime bindings: PASS\n'
