#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/WeatherNow.qml"
STYLED_TEXT="$ROOT/components/primitives/StyledText.qml"
WEATHER_SETTINGS="$ROOT/components/settings/sections/SettingsWeatherSection.qml"
WEATHER_APPLY="$ROOT/js/settings/SettingsApplyWeather.js"
FRAME="$ROOT/components/primitives/ModuleFrame.qml"

for token in \
  'readonly property real contentScale: Math.max(0.01, Math.min(1,' \
  'Number(root.width) / 315' \
  'Number(root.height) / 80' \
  'id: weatherContent' \
  'width: 315' \
  'height: root.height' \
  'scale: root.contentScale' \
  'transformOrigin: Item.TopLeft' \
  'x: root.widePresentation ? Math.max(0, (root.width - width * scale) / 2) : 0' \
  'y: Math.max(0, (root.height - height * scale) / 2)' \
  'Qt.rect(Config.weatherWindColumnX, Config.weatherWindColumnY, Config.weatherWindColumnWidth, root.height)'; do
  qsw_assert_contains "$QML" "$token" "Weather Now adaptive contract: $token"
done
qsw_assert_ancestor_object_contains "$QML" 'WeatherPlaceholder {' 'message: root.statusMessage' 'active: !root.hasData' 'WeatherPlaceholder must remain active without data'
qsw_assert_ancestor_object_contains "$QML" 'MouseArea {' 'acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton' 'anchors.fill: parent' 'Weather mouse actions keep their input area'
qsw_assert_contains "$FRAME" 'readonly property bool widePresentation: root.presentationMode === "wide"' 'ModuleFrame wide presentation contract missing'
qsw_assert_contains "$STYLED_TEXT" 'readonly property real contentWidth: fillText.contentWidth' 'StyledText exposes rendered glyph width for adjacent weather layout'
qsw_assert_contains "$QML" 'function windSpeedTextLeft(containerX, containerWidth, contentWidth, alignment)' 'Wind direction positioning resolves actual aligned speed text'
qsw_assert_contains "$QML" 'function windArrowX(textLeft, arrowWidth, offsetX)' 'Wind direction X offset has a testable position resolver'
qsw_assert_contains "$QML" 'root.windSpeedTextLeft(windSpeed.x, windSpeed.width, windSpeed.contentWidth, Config.weatherRightBlockAlignment)' 'Wind direction glyph anchors to visible speed text'
qsw_assert_contains "$WEATHER_SETTINGS" 'offsetMinimum: -40' 'Wind arrow X control can move left far enough to tune its position'
qsw_assert_contains "$WEATHER_SETTINGS" 'offsetMaximum: 2' 'Wind arrow X control cannot overlap the first digit'
qsw_assert_contains "$WEATHER_APPLY" '["weatherArrowOffsetX", -40, 2]' 'Wind arrow X profile validation matches the safe settings range'
node - "$QML" <<'NODE'
const fs = require('node:fs');
const vm = require('node:vm');
const source = fs.readFileSync(process.argv[2], 'utf8');
function extract(name) {
  const start = source.indexOf(`function ${name}(`);
  if (start < 0) throw new Error(`Missing ${name}`);
  const open = source.indexOf('{', start);
  let depth = 0, quote = '', escaped = false;
  for (let i = open; i < source.length; i++) {
    const ch = source[i];
    if (quote) {
      if (escaped) escaped = false;
      else if (ch === '\\') escaped = true;
      else if (ch === quote) quote = '';
      continue;
    }
    if (ch === '"' || ch === "'") { quote = ch; continue; }
    if (ch === '{') depth++;
    else if (ch === '}' && --depth === 0) return source.slice(start, i + 1);
  }
  throw new Error(`Unbalanced ${name}`);
}
const api = {};
vm.runInNewContext(`${extract('windSpeedTextLeft')}\n${extract('windArrowX')}`, api);
const rightLeft = api.windSpeedTextLeft(36, 47, 25, 'right');
const centerLeft = api.windSpeedTextLeft(36, 47, 25, 'center');
const leftLeft = api.windSpeedTextLeft(36, 47, 25, 'left');
if (rightLeft !== 58 || centerLeft !== 47 || leftLeft !== 36)
  throw new Error(`Alignment positions wrong: right=${rightLeft}, center=${centerLeft}, left=${leftLeft}`);
const baseline = api.windArrowX(rightLeft, 22, 2);
const movedRight = api.windArrowX(rightLeft, 22, 40);
const movedLeft = api.windArrowX(rightLeft, 22, -20);
if (baseline !== rightLeft - 24 || movedRight !== baseline || movedLeft !== baseline - 22)
  throw new Error(`X offset/safety gap wrong: baseline=${baseline}, right=${movedRight}, left=${movedLeft}`);
if (baseline + 22 > rightLeft - 2)
  throw new Error('Wind arrow overlaps the first digit');
console.log('Weather wind-arrow alignment, X direction and non-overlap scenarios: PASS');
NODE
qsw_assert_contains "$QML" 'Config.weatherIconSize' 'Weather Now monochrome SVG inherits the configured square geometry from MorphGeometry'
qsw_assert_contains "$ROOT/components/WeatherForecastItem.qml" 'width: root.forecastIconSize' 'Forecast monochrome SVG uses the configured square icon size'
qsw_assert_contains "$ROOT/components/WeatherIcon.qml" 'sourceSize.width: Math.max(48, Math.round(root.width * 2))' 'Shared SVG renders at 2x source resolution for smooth scaling'
qsw_assert_contains "$QML" 'Config.weatherNowPressureUnitFont || Config.settingsFontFamily' 'Pressure units must use a Cyrillic-capable UI font by default'
qsw_assert_contains "$QML" 'Config.weatherNowWindUnitFont || Config.settingsFontFamily' 'Wind units must use a readable UI font by default'
qsw_assert_contains "$ROOT/components/WeatherList.qml" 'WeatherAttributionLink {' 'Forecast uses a compact Open-Meteo attribution link'
qsw_assert_contains "$ROOT/components/WeatherAttributionLink.qml" 'text:' 'Compact attribution marker explains the source on hover'
qsw_assert_contains "$ROOT/components/WeatherList.qml" 'y: 1' 'Compact forecast credit marker remains at the top edge'
qsw_assert_not_contains "$QML" '(адаптировано)' 'Weather footer must not add redundant adaptation text'
qsw_assert_not_contains "$ROOT/components/WeatherList.qml" '(адаптировано)' 'Forecast footer must not add redundant adaptation text'
for key in weatherTempColumnWidth weatherMiddleBlockWidth weatherWindColumnX weatherWindColumnWidth weatherIconX weatherDescriptionX weatherDescriptionWidth; do
  qsw_assert_contains "$QML" "Config.$key" "user geometry field $key must remain in use"
done
qsw_assert_count "$ROOT/CHECK.sh" 'run_test "$ROOT/tests/weather/test_weather_now_adaptive_presentation.sh"' 1 'Weather adaptive test must be registered exactly once'

# Numeric scenarios exercise fit-to-surface, wide centering and vertical fit.
awk '
function max(a,b) { return a > b ? a : b }
function min(a,b) { return a < b ? a : b }
function near_equal(a,b) { return (a-b < 0 ? b-a : a-b) < 0.000001 }
function scale(w,h) { return max(0.01,min(min(1.0,w/315.0),h/80.0)) }
function wideX(w,h,s) { s=scale(w,h); return max(0.0,(w-315.0*s)/2.0) }
function y(w,h,s) { s=scale(w,h); return max(0.0,(h-h*s)/2.0) }
function expect(label,actual,wanted) {
  if (!near_equal(actual,wanted)) { printf "%s: expected %.8f, got %.8f\n",label,wanted,actual > "/dev/stderr"; failed=1 }
}
BEGIN {
  expect("regular scale",scale(315,80),1.0)
  expect("compact scale",scale(250,80),250/315)
  expect("compact width fit",315*scale(250,80),250)
  expect("compact vertical center",y(250,80),(80-80*(250/315))/2)
  expect("wide center",wideX(420,80),52.5)
  expect("short-surface scale",scale(315,64),0.8)
  expect("short-surface content height",64*scale(315,64),51.2)
  expect("short-surface center",y(315,64),6.4)
  exit failed
}
' || { echo 'Weather Now adaptive geometry scenarios failed' >&2; exit 1; }
printf 'Weather Now compact fit, regular baseline, wide centering and user geometry preservation: OK\n'
