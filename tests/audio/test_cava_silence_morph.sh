#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

source "$ROOT/tests/lib/assertions.sh"
s="$ROOT/components/Cava.qml"
for needle in \
 'readonly property bool graphShouldBeVisible: !Config.cavaHideWhenSilent || root.soundActive' \
 'property real graphVisibilityProgress: graphShouldBeVisible ? 1 : 0' \
 'Behavior on graphVisibilityProgress' \
 'duration: Config.animationDurationForProfile(true, Config.animationCavaMorphProfile, Config.animationCavaMorphDuration, "appearance")' \
 'easing.type: Config.animationEasingType(Config.animationCavaMorphProfile, root.graphShouldBeVisible ? "enter" : "exit")' \
 'easing.bezierCurve: Config.animationBezierCurve(Config.animationCavaMorphProfile, root.graphShouldBeVisible ? "enter" : "exit")' \
 'id: cavaGraphMorph' 'progress: root.graphVisibilityProgress' \
 'visible: root.graphShouldBeVisible || normalizedProgress > 0.001' \
 'opacity: cavaGraphMorph.normalizedProgress' \
 'scale: 0.96 + 0.04 * cavaGraphMorph.normalizedProgress' \
 'active: root.graphShouldBeVisible || cavaGraphMorph.normalizedProgress > 0.001' \
 'acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton'; do
 qsw_assert_contains "$s" "$needle" "$needle"
done
qsw_assert_not_contains "$s" 'visible: !Config.cavaHideWhenSilent || root.soundActive' 'instant hide must not bypass transition'
echo 'CAVA silence MorphGeometry transition and delayed Loader release: OK'
