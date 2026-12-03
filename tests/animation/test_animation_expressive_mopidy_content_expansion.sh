#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

queue="$ROOT/components/mopidy/MopidyQueueTrackRow.qml"
browser="$ROOT/components/mopidy/MopidyFileBrowser.qml"
library="$ROOT/components/mopidy/MopidyLibraryView.qml"
duration='animationDuration: Config.animationDurationForProfile(Config.animationMopidyMorphEnabled, Config.animationMopidyMorphProfile, Config.animationMopidyMorphDuration, "appearance")'

qsw_assert_count "$queue" 'animationProfile: Config.animationMopidyMorphProfile' 2 'queue rows use the Mopidy morph profile twice'
qsw_assert_count "$queue" 'animationPhase: Config.mopidyShowTrackNumbers ? "enter" : "exit"' 1
qsw_assert_count "$queue" 'animationPhase: Config.mopidyTrackArtistDisplayMode === "two-lines" && !!itemData.track.artist ? "enter" : "exit"' 1
qsw_assert_count "$queue" "$duration" 2
qsw_assert_not_contains "$queue" 'animationEasing: Config.animationEasingType("standard"' 'queue rows do not override the selected easing profile'

qsw_assert_count "$browser" 'animationProfile: Config.animationMopidyMorphProfile' 1
qsw_assert_count "$browser" 'animationPhase: controller.fileFilterOpen ? "enter" : "exit"' 1
qsw_assert_count "$browser" "$duration" 1
qsw_assert_not_contains "$browser" 'animationEasing: Config.animationEasingType("standard"'
qsw_assert_count "$library" 'animationProfile: Config.animationMopidyMorphProfile' 1
qsw_assert_count "$library" 'animationPhase: searchResultTextArea.metadataText.length > 0 ? "enter" : "exit"' 1
qsw_assert_count "$library" "$duration" 1
qsw_assert_not_contains "$library" 'animationEasing: Config.animationEasingType("standard"'

qsw_assert_contains "$queue" 'progress: Config.mopidyShowTrackNumbers ? 1 : 0'
qsw_assert_contains "$queue" 'progress: Config.mopidyTrackArtistDisplayMode === "two-lines" && !!itemData.track.artist ? 1 : 0'
qsw_assert_contains "$browser" 'height: Math.max(0, parent.height - 26 - fileFilterMorph.geometryHeight)'
qsw_assert_contains "$library" 'model: controller.searchResults'
printf 'Expressive Mopidy content morph expansion: OK\n'
