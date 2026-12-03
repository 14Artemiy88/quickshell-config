#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
QML="$ROOT/components/WeatherForecastItem.qml"
fail() { echo "Weather forecast live MorphGeometry: FAIL: $*" >&2; exit 1; }

grep -Fq 'import "primitives" as Primitives' "$QML" || fail "shared MorphGeometry import missing"
for token in \
    'id: forecastHighTemperatureMorph' \
    'id: forecastLowTemperatureMorph' \
    'progress: root.hasHighTemperature ? 1 : 0' \
    'progress: root.hasLowTemperature ? 1 : 0' \
    'visible: root.hasHighTemperature || normalizedProgress > 0.001' \
    'visible: root.hasLowTemperature || normalizedProgress > 0.001' \
    'opacity: forecastHighTemperatureMorph.normalizedProgress' \
    'opacity: forecastLowTemperatureMorph.normalizedProgress' \
    'animationDuration: root.forecastMorphDuration' \
    'Config.animationEasingType(Config.animationWeatherMorphProfile'; do
    grep -Fq "$token" "$QML" || fail "missing $token"
done


source "$ROOT/tests/lib/assertions.sh"
qsw_assert_delimiter_balance "$QML" "Weather forecast MorphGeometry delimiter balance"
qsw_assert_count "$QML" 'MorphGeometry {' 2 'only high/low temperatures use MorphGeometry'
qsw_assert_count "$QML" 'Image {' 1 'forecast icon remains a single direct Image'
qsw_assert_count "$QML" 'Text {' 4 'day, icon fallback, high and low text nodes remain separate'
qsw_assert_contains "$QML" 'DashboardCards.normalizeWeatherIconCode(root.entry && root.entry.icon)' 'forecast icon code is normalized'
qsw_assert_contains "$QML" 'source: root.iconCode !== ""' 'forecast image requires normalized icon code'
qsw_assert_contains "$QML" 'root.iconCode + ".png"' 'forecast image path uses normalized icon code'
qsw_assert_contains "$QML" 'forecastIconImage.status !== Image.Ready' 'forecast fallback covers loading and failed images'
qsw_assert_contains "$QML" 'text: "☁"' 'forecast cloud fallback remains'
for name in weatherHourlyIconY weatherDailyIconY weatherHourlyTempY weatherDailyHighTempY weatherDailyLowTempY; do
    qsw_assert_contains "$QML" "$name" "forecast layout binding $name"
done
qsw_assert_not_contains "$QML" 'clip: true' 'forecast morph content must not be clipped'
printf 'Weather forecast live MorphGeometry test: OK\n'
