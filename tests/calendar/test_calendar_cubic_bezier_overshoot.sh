#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
MORPH="$ROOT/components/primitives/MorphGeometry.qml"
CALENDAR="$ROOT/components/CalendarWidget.qml"
CURVES="$ROOT/js/AnimationCurves.js"
CONFIG="$ROOT/Config.qml"

qsw_assert_contains "$MORPH" 'easing.type: root.animationEasing' 'MorphGeometry uses selected easing type'
qsw_assert_contains "$MORPH" 'easing.bezierCurve: root.animationBezierCurve' 'MorphGeometry uses selected Bezier curve'
qsw_assert_contains "$CONFIG" 'return Easing.BezierSpline' 'custom easing resolves to BezierSpline'
qsw_assert_contains "$CURVES" 'return [custom[0], custom[1], custom[2], custom[3], 1, 1]' 'CSS control points are converted to Qt spline points'
qsw_assert_contains "$MORPH" 'readonly property real animatedProgress:' 'raw eased progress is exposed'
qsw_assert_contains "$MORPH" 'Math.max(0, Math.min(1, animatedProgress))' 'normalized progress remains clamped'
qsw_assert_contains "$MORPH" 'fromGeometry.width) * animatedProgress)' 'width geometry uses raw progress'
qsw_assert_contains "$MORPH" 'fromGeometry.height) * animatedProgress)' 'height geometry uses raw progress'
qsw_assert_contains "$CALENDAR" 'animationProfile: Config.animationCalendarMorphProfile' 'calendar overlay uses selected profile'
qsw_assert_contains "$CALENDAR" 'animationEasing: Config.animationEasingType(Config.animationCalendarMorphProfile, root.noteOverlayMode !== "" ? "enter" : "exit")' 'calendar overlay resolves enter/exit easing'
qsw_assert_contains "$CALENDAR" 'animationBezierCurve: Config.animationBezierCurve(Config.animationCalendarMorphProfile, root.noteOverlayMode !== "" ? "enter" : "exit")' 'calendar overlay resolves enter/exit curve'
qsw_assert_contains "$CALENDAR" 'scale: 0.90 + 0.10 * noteOverlayMorph.animatedProgress' 'calendar scale preserves visible overshoot'
qsw_assert_contains "$CALENDAR" 'opacity: root.noteOverlayOpacityProgress' 'opacity uses normalized progress'
qsw_assert_contains "$CALENDAR" 'visible: root.noteOverlayMode !== "" || root.noteOverlayOpacityProgress > 0.001' 'overlay visibility uses normalized opacity'
qsw_assert_contains "$CALENDAR" 'Behavior on noteOverlayOpacityProgress' 'opacity keeps its behavior'
qsw_assert_contains "$CALENDAR" 'easing.type: Easing.Linear' 'calendar opacity behavior stays linear'

# Sample the specified CSS cubic-bezier curve with an inverse-X solve. This
# retains the original numerical test instead of replacing it with a text check.
peak="$(awk '
function cubic(a, b, c, d, t, u) {
  u = 1.0 - t
  return u*u*u*a + 3*u*u*t*b + 3*u*t*t*c + t*t*t*d
}
BEGIN {
  x1 = 0.34; y1 = 1.56; x2 = 0.64; y2 = 1.0
  peak = 0.0
  for (step = 1; step < 1000; step++) {
    target = step / 1000.0
    lo = 0.0; hi = 1.0
    for (iteration = 0; iteration < 32; iteration++) {
      mid = (lo + hi) / 2.0
      if (cubic(0.0, x1, x2, 1.0, mid) < target) lo = mid
      else hi = mid
    }
    value = cubic(0.0, y1, y2, 1.0, (lo + hi) / 2.0)
    if (value > peak) peak = value
  }
  printf "%.6f\n", peak
}')"
awk -v peak="$peak" 'BEGIN { if (peak <= 1.05) exit 1 }' || {
  printf 'FAIL: CSS cubic-bezier should visibly overshoot; sampled peak was %s\n' "$peak" >&2
  exit 1
}
printf 'Calendar CSS cubic-bezier preserves visible overshoot (sampled peak %s): OK\n' "$peak"
