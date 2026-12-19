#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
QML="$ROOT/components/WeatherNow.qml"
fail() { echo "Weather Now live data MorphGeometry: FAIL: $*" >&2; exit 1; }

grep -Fq 'import "primitives" as Primitives' "$QML" || fail "shared primitive import missing"
for token in \
    'id: weatherIconMorph' \
    'progress: root.hasData && root.normalizedIconCode !== "" && Config.weatherIconPlacement !== "off" ? 1 : 0' \
    'visible: (root.hasData && root.normalizedIconCode !== "" && Config.weatherIconPlacement !== "off") || normalizedProgress > 0.001' \
    'id: weatherWindMorph' \
    'progress: root.hasData ? 1 : 0' \
    'visible: root.hasData || normalizedProgress > 0.001' \
    'animationDuration: Config.animationDurationForProfile(Config.animationWeatherMorphEnabled, Config.animationWeatherMorphProfile, Config.animationWeatherMorphDuration, "appearance")' \
    'scale: 0.96 + 0.04 * weatherIconMorph.normalizedProgress' \
    'scale: 0.96 + 0.04 * weatherWindMorph.normalizedProgress' \
    'active: !root.hasData'; do
    grep -Fq "$token" "$QML" || fail "missing $token"
done


source "$ROOT/tests/lib/assertions.sh"
qsw_assert_delimiter_balance "$QML" 'WeatherNow QML delimiter balance'
for token in 'fromGeometry: Qt.rect(' 'toGeometry: Qt.rect(' 'WeatherIcon {' 'anchors.fill: parent' 'opacity: weatherIconMorph.normalizedProgress'; do
    qsw_assert_ancestor_object_contains "$QML" 'Primitives.MorphGeometry {' 'id: weatherIconMorph' "$token" 'weather icon morph structure'
done
qsw_assert_ancestor_object_count "$QML" 'Primitives.MorphGeometry {' 'id: weatherIconMorph' 'Config.weatherIconSize' '>=4' 'icon morph preserves at least four size references'
qsw_assert_contains "$QML" 'DashboardCards.normalizeWeatherIconCode(root.weather && root.weather.icon)' 'weather icon code is normalized'
qsw_assert_contains "$QML" 'weatherDescription: String(root.weather && root.weather.description' 'Weather Now supplies condition text for legacy Gismeteo icon mapping'
qsw_assert_ancestor_object_not_contains "$QML" 'Primitives.MorphGeometry {' 'id: weatherIconMorph' 'clip: true' 'weather icon morph does not clip its image'
for token in \
    'fromGeometry: Qt.rect(Config.weatherWindColumnX, Config.weatherWindColumnY, Config.weatherWindColumnWidth, root.height)' \
    'toGeometry: Qt.rect(Config.weatherWindColumnX, Config.weatherWindColumnY, Config.weatherWindColumnWidth, root.height)' \
    'opacity: weatherWindMorph.normalizedProgress'; do
    qsw_assert_ancestor_object_contains "$QML" 'Primitives.MorphGeometry {' 'id: weatherWindMorph' "$token" 'wind column retains fixed parent geometry and opacity'
done
for field in windArrow windSpeed weatherPressureX weatherDescriptionX weatherDescriptionWidth; do
    qsw_assert_ancestor_object_contains "$QML" 'Primitives.MorphGeometry {' 'id: weatherWindMorph' "$field" "wind column retains $field"
done
qsw_assert_ancestor_object_not_contains "$QML" 'Primitives.MorphGeometry {' 'id: weatherWindMorph' $'\n                visible: root.hasData\n' 'wind column avoids instant child visibility'
qsw_assert_ancestor_object_contains "$QML" 'WeatherPlaceholder {' 'active: !root.hasData' 'active: !root.hasData' 'placeholder activates when weather data is absent'
qsw_assert_ancestor_object_not_contains "$QML" 'WeatherPlaceholder {' 'active: !root.hasData' 'visible: !root.hasData' 'placeholder visibility is not instantaneous'
qsw_assert_count "$ROOT/CHECK.sh" 'run_test "$ROOT/tests/weather/test_weather_now_live_data_morph.sh"' 1 'weather morph test is registered exactly once'
printf 'Weather Now live data MorphGeometry test: OK\n'
