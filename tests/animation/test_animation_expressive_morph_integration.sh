#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"; MORPH="$ROOT/components/primitives/MorphGeometry.qml"
VISIBILITY="$ROOT/components/primitives/AnimatedVisibility.qml"
WEATHER="$ROOT/components/WeatherPlaceholder.qml"; NETWORK="$ROOT/components/NetworkStat.qml"
for token in 'import "js/AnimationCurves.js" as AnimationCurves'; do qsw_assert_contains "$CONFIG" "$token"; done
for token in 'import "../.."' 'property string animationProfile: "ease-in-out"' 'property string animationPhase: "enter"' 'property var animationBezierCurve: Config.animationBezierCurve(root.animationProfile, root.animationPhase)' 'easing.type: root.animationEasing' 'easing.bezierCurve: root.animationBezierCurve' 'Behavior on progress'; do qsw_assert_contains "$MORPH" "$token"; done
for token in 'easing.bezierCurve: Config.animationBezierCurve(root.activeAnimationProfile, "enter")' 'easing.bezierCurve: Config.animationBezierCurve(root.activeAnimationProfile, "exit")' 'property: "transitionProgress"'; do qsw_assert_contains "$VISIBILITY" "$token"; done
for token in 'animationProfile: Config.animationWeatherMorphProfile' 'animationPhase: root.active ? "enter" : "exit"'; do qsw_assert_contains "$WEATHER" "$token"; done
for token in 'animationProfile: Config.animationNetworkMorphProfile' 'animationPhase: Config.networkShowUpload ? "enter" : "exit"' 'animationPhase: Config.networkShowDownload ? "enter" : "exit"'; do qsw_assert_contains "$NETWORK" "$token"; done
qsw_assert_count "$NETWORK" 'animationProfile: Config.animationNetworkMorphProfile' 2 'both Network direction morphs have profiles'
qsw_assert_count "$VISIBILITY" 'property: "transitionProgress"' 2 'show and hide use shared progress'
printf 'Expressive easing is wired into shared morph primitives and pilot components: OK\n'
