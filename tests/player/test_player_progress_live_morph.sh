#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
QML="$ROOT/components/Player.qml"
source "$ROOT/tests/lib/assertions.sh"
qsw_assert_contains "$QML" 'import "primitives" as Primitives' 'shared morph primitive import is present'
for token in \
    'readonly property real playerProgressHeight: root.effectivePlayerProgressTrackHeight' \
    'id: playerProgressMorph' \
    'progress: Config.playerShowProgress ? 1 : 0' \
    'visible: Config.playerShowProgress || normalizedProgress > 0.001' \
    'enabled: Config.playerShowProgress' \
    'animationDuration: Config.animationDurationForProfile(Config.animationPlayerMorphEnabled, Config.animationPlayerMorphProfile, Config.animationPlayerMorphDuration, "appearance")' \
    'animationEasing: Config.animationEasingType(Config.animationPlayerMorphProfile, Config.playerShowProgress ? "enter" : "exit")' \
    'opacity: playerProgressMorph.normalizedProgress' \
    'scale: 0.96 + 0.04 * playerProgressMorph.normalizedProgress' \
    'anchors.fill: parent' 'id: progress'; do
    qsw_assert_contains "$QML" "$token" 'player progress morph contract'
done
for token in \
    'fromGeometry: Qt.rect(0, root.height - root.effectivePlayerProgressY - root.playerProgressHeight, root.width, root.playerProgressHeight)' \
    'toGeometry: fromGeometry' \
    $'Slider {\n                id: progress\n                anchors.fill: parent' \
    'root.requestSeek(target)' 'onMoved: root.requestSeek(value)'; do
    qsw_assert_ancestor_object_contains "$QML" 'Primitives.MorphGeometry {' 'id: playerProgressMorph' "$token" 'progress morph preserves fixed geometry and seek behavior'
done
qsw_assert_ancestor_object_not_contains "$QML" 'Primitives.MorphGeometry {' 'id: playerProgressMorph' 'anchors.bottom:' 'progress slider remains inside fixed slot'
qsw_assert_ancestor_object_not_contains "$QML" 'Slider {' 'id: progress' 'visible:' 'nested slider stays alive until exit transition completes'
qsw_assert_ancestor_object_not_contains "$QML" 'Slider {' 'id: progress' 'anchors.bottom:' 'nested slider does not use a bottom anchor'
printf 'Player progress live MorphGeometry structure and seek interactions: OK\n'
