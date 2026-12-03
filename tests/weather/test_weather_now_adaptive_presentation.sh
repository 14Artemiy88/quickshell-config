#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/WeatherNow.qml"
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
qsw_assert_ancestor_object_contains "$QML" 'MouseArea {' 'acceptedButtons: Qt.RightButton' 'anchors.fill: parent' 'Weather context menu must keep its input area'
qsw_assert_contains "$FRAME" 'readonly property bool widePresentation: root.presentationMode === "wide"' 'ModuleFrame wide presentation contract missing'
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
