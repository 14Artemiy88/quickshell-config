#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

source "$ROOT/tests/lib/assertions.sh"
curves="$ROOT/js/AnimationCurves.js"; morph="$ROOT/components/primitives/MorphGeometry.qml"
visibility="$ROOT/components/primitives/AnimatedVisibility.qml"; group="$ROOT/components/settings/primitives/SettingsAnimationGroup.qml"; config="$ROOT/Config.qml"
qsw_assert_contains "$curves" '"ease-in-out": [0.42, 0, 0.58, 1, 1, 1]' 'ease-in-out profile'
qsw_assert_contains "$config" 'return Easing.BezierSpline' 'Bezier interpolation'
qsw_assert_contains "$morph" 'opacity: 1' 'MorphGeometry opacity stays independent'
qsw_assert_contains "$morph" 'scale: 1' 'MorphGeometry scale stays independent'
qsw_assert_not_contains "$morph" 'spatialProfileActive' 'obsolete spatial profile gate'
qsw_assert_not_contains "$morph" 'effectsProfileActive' 'obsolete effects profile gate'
qsw_assert_not_contains "$visibility" 'activeAnimationProfile === "effects"' 'appearance style independent from effects profile'
qsw_assert_not_contains "$visibility" 'activeAnimationProfile === "spatial"' 'appearance style independent from spatial profile'
qsw_assert_contains "$visibility" 'root.usesOpacity() ? Math.max(0, Math.min(1, 1 - root.transitionProgress)) : 1' 'visibility opacity policy'
qsw_assert_contains "$visibility" 'root.activeAnimationStyle === "fade"' 'fade style selector'
qsw_assert_contains "$visibility" 'Config.animationEasingType(root.activeAnimationProfile, "enter")' 'enter easing'
qsw_assert_contains "$visibility" 'Config.animationEasingType(root.activeAnimationProfile, "exit")' 'exit easing'
qsw_assert_contains "$group" 'Функция сглаживания' 'easing editor label'
qsw_assert_contains "$group" 'cubic-bezier()' 'custom curve option'
echo 'CSS easing profiles control interpolation only; appearance style remains independent: OK'
