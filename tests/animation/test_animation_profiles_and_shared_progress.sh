#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"; QML="$ROOT/components/primitives/AnimatedVisibility.qml"; CURVES="$ROOT/js/AnimationCurves.js"
for token in 'function animationEasingType(profile, phase)' 'AnimationCurves.normalizeProfile(profile)' 'return Easing.BezierSpline' 'function easingType() { return animationEasingType("ease-out", "enter") }' 'Durations are controlled by each module'; do qsw_assert_contains "$CONFIG" "$token"; done
for token in 'property string animationProfile: "ease-in-out"' 'property string activeAnimationProfile: "ease-in-out"' 'Config.animationEasingType(root.activeAnimationProfile, "enter")' 'Config.animationEasingType(root.activeAnimationProfile, "exit")' 'function handleAnimationProfileChange()' 'onAnimationProfileChanged: handleAnimationProfileChange()' 'property int duration: Config.animationDuration(250, "appearance")' 'x: root.transitionProgress * root.activeHiddenX' 'y: root.transitionProgress * root.activeHiddenY' 'opacity: root.usesOpacity() ? Math.max(0, Math.min(1, 1 - root.transitionProgress)) : 1'; do qsw_assert_contains "$QML" "$token"; done
for token in 'function parseBezier(value)' 'function normalizeProfile(profile)'; do qsw_assert_contains "$CURVES" "$token"; done
qsw_assert_count "$QML" 'property: "transitionProgress"' 2 'two transition animations share one progress property'
for token in 'property: "opacity"' 'property: "x"' 'property: "y"'; do qsw_assert_not_contains "$QML" "$token" 'obsolete independent animated properties removed'; done
printf 'Shared CSS easing functions and synchronized transition progress remain wired: OK\n'
