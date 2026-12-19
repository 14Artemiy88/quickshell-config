#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MAIN="$ROOT/components/mopidy/Mopidy.qml"
TOP="$ROOT/components/mopidy/MopidyTopPanel.qml"

# A stop action is relevant while actively playing or paused, but not after
# playback has stopped or while the status is unknown.
grep -Fq 'readonly property bool playbackCanStop: root.mopidyPlaybackState === "playing"' "$MAIN"
grep -Fq '|| root.mopidyPlaybackState === "paused"' "$MAIN"

# Both the icon-slot layout calculation and the actual Stop control use the
# same state predicate, so hiding Stop also closes its gap in the icon row.
expected='Config.mopidyShowStopIcon && controller.queueAvailable && controller.tracks.length > 0 && controller.playbackCanStop'
test "$(grep -Fc "if (id === \"stop\") return $expected" "$TOP")" -eq 1
test "$(grep -Fc "visible: $expected" "$TOP")" -eq 1

# The Stop command itself is unchanged.
grep -Fq 'onClicked: controller.stopPlayback()' "$TOP"

source "$ROOT/tests/lib/assertions.sh"
qsw_assert_delimiter_balance "$TOP" "test_mopidy_stop_button_visibility MopidyTopPanel.qml delimiter balance"
printf 'test_mopidy_stop_button_visibility: OK\n'
