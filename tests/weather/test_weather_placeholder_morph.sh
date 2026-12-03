#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WEATHER="$ROOT/components/WeatherPlaceholder.qml"
LIST="$ROOT/components/WeatherList.qml"
source "$ROOT/tests/lib/assertions.sh"
qsw_assert_not_contains "$WEATHER" 'clip: true' 'placeholder must not clip text/button during scale morph'
for needle in \
 'opacity: placeholderMorph.normalizedProgress' \
 'scale: 0.97 + 0.03 * placeholderMorph.normalizedProgress' \
 'transformOrigin: Item.Center' \
 'Primitives.StyledTextButton {' \
 'root.weatherService.manualRefresh()' \
 'root.settingsRequested()'; do
 qsw_assert_contains "$WEATHER" "$needle" "Weather placeholder morph contract: $needle"
done
qsw_assert_not_contains "$LIST" 'visible: !root.hasData' 'outer list visibility must not interrupt exit transition'
qsw_assert_contains "$LIST" 'WeatherPlaceholder {' 'placeholder remains inside fixed parent layout'
echo 'Weather placeholder entry/exit MorphGeometry and fixed parent layout: OK'
