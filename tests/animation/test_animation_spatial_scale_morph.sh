#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
QML="$ROOT/components/primitives/AnimatedVisibility.qml"
MORPH="$ROOT/components/primitives/MorphGeometry.qml"
CURVES="$ROOT/js/AnimationCurves.js"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 'property string animationProfile: "ease-in-out"' \
 'property string activeAnimationProfile: "ease-in-out"' \
 'x: root.transitionProgress * root.activeHiddenX' \
 'y: root.transitionProgress * root.activeHiddenY' \
 'root.usesOpacity() ? Math.max(0, Math.min(1, 1 - root.transitionProgress)) : 1'; do
 qsw_assert_contains "$QML" "$needle" "AnimatedVisibility CSS timing contract: $needle"
done
qsw_assert_count "$QML" 'property: "transitionProgress"' 2 'transition progress has separate x/y animation targets'
qsw_assert_not_contains "$QML" 'property: "scale"' 'legacy scale animation must be removed'
qsw_assert_not_contains "$QML" 'spatialScale' 'legacy spatial scale property must be absent'
qsw_assert_not_contains "$QML" 'effectsProfile' 'legacy effects profile must be absent'
qsw_assert_contains "$MORPH" 'opacity: 1' 'MorphGeometry remains neutral by default'
qsw_assert_contains "$MORPH" 'scale: 1' 'MorphGeometry remains neutral by default'
qsw_assert_contains "$CURVES" 'function normalizeProfile(profile)' 'CSS easing profile normalizer exists'
qsw_assert_contains "$CURVES" 'function parseBezier(value)' 'CSS cubic-bezier parser exists'
echo 'Legacy spatial/effects transforms are removed; CSS easing only changes transition timing: OK'
