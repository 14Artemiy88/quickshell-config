#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
ROW="$ROOT/components/mopidy/MopidyQueueTrackRow.qml"; MAIN="$ROOT/components/mopidy/Mopidy.qml"
for fragment in 'readonly property bool oneLineModeSettled: Config.mopidyTrackArtistDisplayMode === "one-line"' '&& artistLineMorph.normalizedProgress <= 0.001' 'return trackTextArea.oneLineModeSettled' '? controller.formatOneLineTrack(artistName, trackName)' ': trackName' 'textFormat: trackTextArea.oneLineModeSettled ? Text.StyledText : Text.PlainText'; do qsw_assert_contains "$ROW" "$fragment"; done
qsw_assert_contains "$MAIN" 'Config.mopidyTrackArtistSeparator'
qsw_assert_section_contains "$ROW" 'text: {' 'textFormat:' '? controller.formatOneLineTrack(artistName, trackName)' 'one-line format is scoped to title binding'
qsw_assert_section_contains "$ROW" 'text: {' 'textFormat:' ': trackName' 'two-line mode keeps plain track title'
printf 'Mopidy artist separator mode regression: OK\n'
