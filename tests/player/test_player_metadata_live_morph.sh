#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
QML="$ROOT/components/Player.qml"
source "$ROOT/tests/lib/assertions.sh"
qsw_assert_contains "$QML" 'import "primitives" as Primitives' 'shared morph primitive import is present'
for token in \
    'id: playerMetadataMorph' \
    'visible: root.playerMetadataTargetHeight > 0 || normalizedProgress > 0.001' \
    'progress: root.playerMetadataMaxHeight > 0 ? root.playerMetadataTargetHeight / root.playerMetadataMaxHeight : 0' \
    'animationDuration: Config.animationDurationForProfile(Config.animationPlayerMorphEnabled, Config.animationPlayerMorphProfile, Config.animationPlayerMorphDuration, "appearance")' \
    'animationEasing: Config.animationEasingType(Config.animationPlayerMorphProfile, root.playerMetadataExpanding ? "enter" : "exit")' \
    'readonly property int playerMetadataLineCount:' \
    'readonly property real playerMetadataTargetHeight:' \
    'readonly property real playerMetadataMaxHeight:' \
    'readonly property real playerMetadataClipSafety: 3' \
    'property bool playerMetadataExpanding: true' \
    'onPlayerMetadataTargetHeightChanged:' \
    'anchors.fill: parent'; do
    qsw_assert_contains "$QML" "$token" 'player metadata live morph contract'
done
qsw_assert_count "$QML" 'readonly property real playerMetadataSpacing:' 1
qsw_assert_count "$QML" 'readonly property int playerMetadataLineCount:' 1
for token in \
    'parent.height - root.effectivePlayerMetadataY + root.effectivePlayerMetaY' \
    'parent.height - root.effectivePlayerMetadataY + root.effectivePlayerMetaY - root.playerMetadataMaxHeight' \
    'root.playerMetadataMaxHeight + root.playerMetadataClipSafety' \
    'root.playerMetadataTargetHeight / root.playerMetadataMaxHeight' \
    'visible: !!root.player.first_line' 'visible: !!root.player.second_line' 'visible: !!root.player.third_line' \
    'outlineColor: Config.playerTextOutlineColor'; do
    qsw_assert_ancestor_object_contains "$QML" 'Primitives.MorphGeometry {' 'id: playerMetadataMorph' "$token" 'metadata stack morph contains clipping/layout contract'
done
qsw_assert_ancestor_object_not_contains "$QML" 'Primitives.MorphGeometry {' 'id: playerMetadataMorph' 'anchors.bottom: parent.bottom' 'old fixed-height bottom anchor is absent'
qsw_assert_contains "$QML" $'Text {\n        id: pauseButton' 'playback controls remain present'
qsw_assert_contains "$QML" 'id: playbackToggleMouse' 'background playback click handling remains present'
qsw_assert_contains "$ROOT/CHECK.sh" 'run_test "$ROOT/tests/player/test_player_metadata_live_morph.sh"' 'metadata morph test stays registered'
awk 'BEGIN { for (p = 0.1; p <= 1.0001; p += 0.15) { nominal = 54 * p; clip = (54 + 3) * p; if (clip < nominal + 0.29) exit 1 } }' || { echo '3px clip safety buffer must exceed nominal content height throughout non-zero animation progress' >&2; exit 1; }
printf 'Player metadata live MorphGeometry: OK\n'
