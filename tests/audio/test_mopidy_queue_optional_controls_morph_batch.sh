#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
QUEUE="$ROOT/components/mopidy/MopidyQueueTrackRow.qml"
PLAYLIST="$ROOT/components/mopidy/MopidyPlaylistContents.qml"
for file in "$QUEUE" "$PLAYLIST"; do test -f "$file"; done

# Mopidy runtime queue and playlist order now share the same drag-reorder primitive.
[[ $(grep -Fc 'Primitives.DragReorderHandle {' "$QUEUE") -eq 1 ]]
[[ $(grep -Fc 'Primitives.DragReorderHandle {' "$PLAYLIST") -eq 1 ]]
! grep -Fq 'Primitives.MoveArrowButton {' "$QUEUE"
! grep -Fq 'Primitives.MoveArrowButton {' "$PLAYLIST"

# The queue track-number slot changes width on the shared progress value, so its text area reflows smoothly.
grep -Fq 'readonly property real numberWidth: trackNumberSlot.width' "$QUEUE"
grep -Fq 'width: trackNumberMorph.geometryWidth' "$QUEUE"
grep -Fq 'fromGeometry: Qt.rect(0, 0, 0, parent.height)' "$QUEUE"
grep -Fq 'toGeometry: Qt.rect(0, 0, 18, parent.height)' "$QUEUE"
grep -Fq 'progress: Config.mopidyShowTrackNumbers ? 1 : 0' "$QUEUE"
grep -Fq 'visible: Config.mopidyShowTrackNumbers || normalizedProgress > 0.001' "$QUEUE"
grep -Fq 'width: parent.width - trackRow.numberWidth - trackRow.durationWidth - trackRow.actionWidth - 15' "$QUEUE"
grep -Fq 'opacity: trackNumberMorph.normalizedProgress' "$QUEUE"
grep -Fq 'xScale: trackNumberMorph.normalizedProgress' "$QUEUE"
if sed -n '/id: trackNumberMorph/,/^            }/p' "$QUEUE" | grep -Fq 'clip: true'; then
    echo 'Mopidy track-number morph must not clip its text' >&2
    exit 1
fi


source "$ROOT/tests/lib/assertions.sh"
qsw_assert_delimiter_balance "$QUEUE" "test_mopidy_queue_optional_controls_morph_batch delimiter balance"
qsw_assert_delimiter_balance "$PLAYLIST" "test_mopidy_queue_optional_controls_morph_batch delimiter balance"
printf 'test_mopidy_queue_optional_controls_morph_batch: OK\n'
