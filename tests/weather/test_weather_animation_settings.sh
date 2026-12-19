#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
C="$ROOT/Config.qml"; D="$ROOT/js/settings/SettingsDefaults.js"; P="$ROOT/js/settings/SettingsPersistence.js"; A="$ROOT/js/settings/SettingsApplyBehaviour.js"; PRO="$ROOT/js/settings/SettingsProfiles.js"; R="$ROOT/js/settings/SettingsResets.js"; SETTINGS="$ROOT/Settings.qml"; RESET_VISIBILITY="$ROOT/js/settings/SettingsResetVisibility.js"; REG="$ROOT/js/settings/SettingsPageRegistry.js"; NAV="$ROOT/js/settings/SettingsSubTabScopes.js"; PAGE="$ROOT/components/settings/SettingsPageContent.qml"; SEC="$ROOT/components/settings/sections/SettingsWeatherAnimationSection.qml"; NOW="$ROOT/components/WeatherNow.qml"; PLACE="$ROOT/components/WeatherPlaceholder.qml"; FORECAST="$ROOT/components/WeatherForecastItem.qml"; LIST="$ROOT/components/WeatherList.qml"; SCOPE_REG="$ROOT/js/settings/SettingsScopeRegistry.js"
keys=(animationWeatherMorphEnabled animationWeatherMorphDuration animationWeatherHourlyDuration animationWeatherMorphProfile)
defaults=('property bool animationWeatherMorphEnabled: SettingsDefaults.value("animationWeatherMorphEnabled")' 'property int animationWeatherMorphDuration: SettingsDefaults.value("animationWeatherMorphDuration")' 'property int animationWeatherHourlyDuration: SettingsDefaults.value("animationWeatherHourlyDuration")' 'property string animationWeatherMorphProfile: SettingsDefaults.value("animationWeatherMorphProfile")')
for i in "${!keys[@]}"; do key="${keys[$i]}"; token="${defaults[$i]}"; qsw_assert_contains "$C" "$token"; qsw_assert_contains "$D" "$key: "; qsw_assert_contains "$R" "\"$key\""; if [[ "$key" != animationWeatherMorphEnabled ]]; then qsw_assert_contains "$P" "$key: config.$key"; fi; done
qsw_assert_not_contains "$P" 'animationWeatherMorphEnabled: config.animationWeatherMorphEnabled'
for token in 'animationWeatherMorphEnabled' 'var legacyWeatherMorphEnabled = o.animationWeatherMorphEnabled' 'Config.animationWeatherMorphEnabled = true' 'if (legacyWeatherMorphEnabled === false)' 'Config.animationWeatherMorphProfile = "none"' 'Math.max(0, Math.min(5000, Math.round(weatherMorphDuration)))' 'Math.max(0, Math.min(5000, Math.round(weatherHourlyDuration)))' 'applyMorphProfile(Config, o, "animationWeatherMorphProfile")'; do qsw_assert_contains "$A" "$token"; done
qsw_assert_contains "$SCOPE_REG" 'weather: ["weather", "animationWeather"]'; qsw_assert_contains "$SCOPE_REG" 'weatherNow: ["weather", "animationWeather"]'
qsw_assert_contains "$RESET_VISIBILITY" '.import "SettingsScopeRegistry.js" as ScopeRegistry'; qsw_assert_contains "$RESET_VISIBILITY" 'ScopeRegistry.hasChanges(root, scope, argument)'
qsw_assert_contains "$REG" '{ id: "weather", saveScope: "weather", subTabs: ["Общие", "Сейчас", "По часам", "По дням", "Анимация"] }'
qsw_assert_contains "$NAV" '{ keys: ["animationWeatherMorphDuration", "animationWeatherHourlyDuration", "animationWeatherMorphProfile"] }'
qsw_assert_contains "$PAGE" 'SettingsWeatherAnimationSection {'
for token in 'currentPageSubTabIndex === 4' 'import "../../.."' 'SettingsAnimationGroup {' 'duration: Config.animationWeatherMorphDuration' 'profile: Config.animationWeatherMorphProfile' 'onDurationEdited:' 'onProfileEdited:' 'targetProperty: "animationWeatherHourlyDuration"'; do qsw_assert_contains "$SEC" "$token"; done
qsw_assert_not_contains "$SEC" 'animationsEnabled:'; qsw_assert_not_contains "$SEC" 'onAnimationEnabledEdited:'; qsw_assert_not_contains "$SEC" 'visible: Config.animationWeatherMorphProfile !== "none"'
COUNT="$(grep -Foc 'animationDuration: Config.animationDurationForProfile(Config.animationWeatherMorphEnabled, Config.animationWeatherMorphProfile, Config.animationWeatherMorphDuration, "appearance")' "$NOW")"; [[ "$COUNT" -eq 3 ]] || { echo "WeatherNow expected 3 profile-aware transitions, got $COUNT" >&2; exit 1; }
COUNT="$(grep -Foc 'animationProfile: Config.animationWeatherMorphProfile' "$NOW")"; [[ "$COUNT" -eq 3 ]] || { echo "WeatherNow expected 3 profile bindings, got $COUNT" >&2; exit 1; }
qsw_assert_contains "$PLACE" 'animationDuration: Config.animationDurationForProfile(Config.animationWeatherMorphEnabled, Config.animationWeatherMorphProfile, Config.animationWeatherMorphDuration, "appearance")'
qsw_assert_contains "$PLACE" 'animationProfile: Config.animationWeatherMorphProfile'
qsw_assert_count "$FORECAST" 'animationDuration: root.forecastMorphDuration' 2
qsw_assert_count "$FORECAST" 'animationProfile: Config.animationWeatherMorphProfile' 2
qsw_assert_contains "$FORECAST" 'readonly property int forecastMorphDuration: Config.animationDurationForProfile(Config.animationWeatherMorphEnabled, Config.animationWeatherMorphProfile, Config.animationWeatherMorphDuration, "appearance")'
qsw_assert_contains "$LIST" 'readonly property int hourlyMorphDuration: Config.animationDurationForProfile(Config.animationWeatherMorphEnabled, Config.animationWeatherMorphProfile, Config.animationWeatherHourlyDuration, "appearance")'
qsw_assert_count "$LIST" 'animationProfile: Config.animationWeatherMorphProfile' 1
qsw_assert_contains "$LIST" 'easing.type: Config.animationEasingType(Config.animationWeatherMorphProfile, root.hourlyMorphPhase)'
qsw_assert_contains "$LIST" 'easing.bezierCurve: Config.animationBezierCurve(Config.animationWeatherMorphProfile, root.hourlyMorphPhase)'
qsw_assert_contains "$FORECAST" 'WeatherIcon {'
qsw_assert_section_not_contains "$FORECAST" 'WeatherIcon {' 'Primitives.MorphGeometry {' 'MorphGeometry'
for file in "$NOW" "$PLACE" "$FORECAST"; do qsw_assert_not_contains "$file" 'animationDuration: Config.animationDuration(180, "appearance")'; done
qsw_assert_not_contains "$LIST" 'animationDuration: Config.animationDuration(220, "appearance")'
echo 'Weather animation settings: defaults, persistence, profile scopes, reset, UI routing, all live morphs and hourly scroll: OK'
