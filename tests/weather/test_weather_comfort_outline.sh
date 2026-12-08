#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
FILE="$ROOT/components/WeatherNow.qml"
START='id: weatherComfortLabel'
END='id: weatherIconMorph'
for fragment in \
    'property string comfortValue:' 'property var outlineOffsets:' 'Config.weatherComfortOutlineWidth' \
    'color: Config.weatherComfortOutlineColor' 'z: -1' 'z: 1' 'Config.weatherNowComfortColor : Config.textMuted' \
    'Math.max(0, Math.min(4' 'var radius = thickness * 0.5' 'var sampleCount = 8' \
    'Math.cos(angle) * radius' 'Math.sin(angle) * radius' \
    'readonly property bool shouldShow: Config.weatherShowComfort && comfortValue !== ""'; do
    qsw_assert_section_contains "$FILE" "$START" "$END" "$fragment" "comfort outline block: $fragment"
done
qsw_assert_section_not_contains "$FILE" "$START" "$END" 'style: Text.Outline' 'Qt Text.Outline has no configurable stroke width'
qsw_assert_section_not_contains "$FILE" "$START" "$END" 'for (var oy = -thickness' 'outline must not use a full-pixel square grid'
echo 'Weather comfort temperature outline renderer: OK'
