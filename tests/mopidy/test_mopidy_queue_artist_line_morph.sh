#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/mopidy/MopidyQueueTrackRow.qml"
GEOMETRY="$ROOT/js/mopidy/TrackArtistGapGeometry.js"
source "$ROOT/tests/lib/assertions.sh"
qsw_assert_contains "$FILE" 'import "../primitives" as Primitives' 'shared MorphGeometry primitive import'
qsw_assert_contains "$FILE" 'import "../../js/mopidy/TrackArtistGapGeometry.js" as TrackArtistGapGeometry' 'shared artist-gap geometry import'
qsw_assert_contains "$FILE" 'id: artistLineMorph' 'artist line morph identity'
qsw_assert_contains "$FILE" 'Config.mopidyTrackArtistDisplayMode === "two-lines" && !!itemData.track.artist' 'artist visibility requires two-line mode and metadata'
qsw_assert_contains "$FILE" 'fromGeometry: Qt.rect(0, parent.height, parent.width, 0)' 'artist line enters from below with zero height'
qsw_assert_contains "$FILE" 'toGeometry: Qt.rect(0, trackTextArea.artistLineY, parent.width, trackTextArea.artistLineHeight)' 'artist line target geometry is derived from row layout'
qsw_assert_contains "$FILE" 'progress: Config.mopidyTrackArtistDisplayMode === "two-lines" && !!itemData.track.artist ? 1 : 0' 'artist line morph tracks display mode and metadata'
qsw_assert_contains "$FILE" 'artistLineMorph.normalizedProgress <= 0.001' 'one-line title formatting waits for exit completion'
qsw_assert_contains "$FILE" 'height: controller.effectiveTrackRowHeight' 'queue row height remains controller-owned'
qsw_assert_not_contains "$FILE" 'visible: Config.mopidyTrackArtistDisplayMode === "two-lines" && !!itemData.track.artist' 'immediate artist visibility is not used'
qsw_assert_contains "$FILE" 'animationProfile: Config.animationMopidyMorphProfile' 'Mopidy expressive profile drives the transition'
qsw_assert_contains "$FILE" 'animationDuration: Config.animationDurationForProfile(Config.animationMopidyMorphEnabled, Config.animationMopidyMorphProfile, Config.animationMopidyMorphDuration, "appearance")' 'Mopidy morph duration is profile-aware'
qsw_assert_contains "$FILE" 'animationPhase: Config.mopidyTrackArtistDisplayMode === "two-lines" && !!itemData.track.artist ? "enter" : "exit"' 'artist line uses enter/exit phases'
qsw_assert_contains "$FILE" 'readonly property real artistGap: TrackArtistGapGeometry.normalizedGap(Config.mopidyTrackArtistGap)' 'artist gap is normalized once'
qsw_assert_contains "$FILE" 'TrackArtistGapGeometry.artistLineY(' 'artist line vertical position uses shared geometry'
qsw_assert_contains "$FILE" 'TrackArtistGapGeometry.artistLineHeight(' 'artist line height uses shared geometry'
qsw_assert_contains "$FILE" 'TrackArtistGapGeometry.titleHeight(' 'title height uses shared geometry'
for helper in 'function normalizedGap(value)' 'Math.max(0, Math.min(8, Number(value) || 0))' 'function baseSplitY(rowHeight)' 'function artistLineY(baseY, gap)' 'function artistLineHeight(rowHeight, baseY, gap)' 'function titleHeight(splitY, gap, progress)' 'return Math.max(1, Number(splitY) - normalizedGap(gap) * Number(progress))'; do
    qsw_assert_contains "$GEOMETRY" "$helper" "artist geometry helper: $helper"
done
printf 'Mopidy queue artist line morph: shared gap-aware geometry and animated enter/exit: OK\n'
