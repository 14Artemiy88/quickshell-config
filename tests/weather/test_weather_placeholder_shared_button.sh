#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WEATHER="$ROOT/components/WeatherPlaceholder.qml"
BUTTON="$ROOT/components/primitives/StyledTextButton.qml"
CHECK="$ROOT/CHECK.sh"
for file in "$WEATHER" "$BUTTON"; do test -f "$file"; done

grep -Fq 'import "primitives" as Primitives' "$WEATHER"
grep -Fq 'Primitives.StyledTextButton {' "$WEATHER"
grep -Fq 'id: refreshButton' "$WEATHER"
grep -Fq 'enabled: root.tokenMissing || (root.weatherService !== null && !root.retryLocked)' "$WEATHER"
grep -Fq 'textFontFamily: Config.font' "$WEATHER"
grep -Fq 'textFontPixelSize: Config.uiFontSize(11)' "$WEATHER"
grep -Fq 'textColor: enabled ? Config.text : Config.textDisabled' "$WEATHER"
grep -Fq 'normalBackground: enabled ? Config.background : Config.playerOverlay' "$WEATHER"
grep -Fq 'cornerRadius: Config.radius' "$WEATHER"
grep -Fq 'root.settingsRequested()' "$WEATHER"
grep -Fq 'root.weatherService.manualRefresh()' "$WEATHER"


source "$ROOT/tests/lib/assertions.sh"
qsw_assert_delimiter_balance "$WEATHER" 'WeatherPlaceholder QML delimiter balance'
qsw_assert_delimiter_balance "$BUTTON" 'StyledTextButton QML delimiter balance'
if grep -Eq '^[[:space:]]*Button[[:space:]]*\\{' "$WEATHER"; then
    echo 'WeatherPlaceholder still has a standalone Controls.Button' >&2; exit 1
fi
qsw_assert_not_contains "$WEATHER" 'contentItem: Text {' 'Weather button must not duplicate content styling'
qsw_assert_not_contains "$WEATHER" 'background: Rectangle {' 'Weather button must not duplicate background styling'
qsw_assert_contains "$BUTTON" 'property color textColor' 'StyledTextButton exposes text color'
qsw_assert_contains "$BUTTON" 'property color normalBackground' 'StyledTextButton exposes background color'
qsw_assert_contains "$CHECK" 'test_weather_placeholder_shared_button.sh' 'Weather placeholder test is registered'
printf 'Weather placeholder refresh/settings action uses shared StyledTextButton and preserves disabled state: OK\n'
