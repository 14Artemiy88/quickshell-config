#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MAIN="$ROOT/components/mopidy/Mopidy.qml"
ALBUM="$ROOT/components/mopidy/MopidyAlbumHeader.qml"
TRACK="$ROOT/components/mopidy/MopidyQueueTrackRow.qml"

grep -Fq 'MopidyWidgets.MopidyAlbumHeader {' "$MAIN"
grep -Fq 'MopidyWidgets.MopidyQueueTrackRow {' "$MAIN"
grep -Fq 'model: root.queueItems' "$MAIN"
grep -Fq 'onContentYChanged: root.updateStickyAlbum()' "$MAIN"
grep -Fq 'property var controller' "$ALBUM"
grep -Fq 'property bool stickyHeader: false' "$ALBUM"
grep -Fq 'controller.removeAlbum(itemData.tlids)' "$ALBUM"
grep -Fq 'property var controller' "$TRACK"
# RichText disables Text.elide in Qt Quick; StyledText preserves basic artist markup and supports elision.
# The display mode only switches to the formatted one-line title after the artist row has fully collapsed.
grep -Fq 'textFormat: trackTextArea.oneLineModeSettled ? Text.StyledText : Text.PlainText' "$TRACK"
grep -Fq 'controller.formatOneLineTrack(artistName, trackName)' "$TRACK"
grep -Fq 'artistLineMorph.normalizedProgress <= 0.001' "$TRACK"
grep -Fq 'elide: Text.ElideRight' "$TRACK"
if grep -Fq 'Text.RichText' "$TRACK"; then
    echo 'Mopidy queue title uses RichText, which disables eliding' >&2
    exit 1
fi
grep -Fq 'Primitives.DragReorderHandle {' "$TRACK"
grep -Fq 'reorderAdapter: controller.queueReorderAdapter' "$TRACK"
grep -Fq 'itemIndex: Number(itemData.queueIndex)' "$TRACK"
grep -Fq 'dropIndicatorHost: controller.queueReorderHost' "$TRACK"
grep -Fq 'controller.setQueueReorderDragging(dragging, queueReorderHandle)' "$TRACK"
grep -Fq 'controller.updateQueueDragPosition(sceneX, sceneY)' "$TRACK"
grep -Fq 'controller.moveTrack(Number(itemData.track.tlid), toIndex)' "$TRACK"
if grep -Fq 'Primitives.MoveArrowButton {' "$TRACK"; then
    echo 'Mopidy queue still uses the legacy up/down arrows' >&2
    exit 1
fi
grep -Fq 'controller.removeTrack(Number(itemData.track.tlid))' "$TRACK"
grep -Fq 'controller.playTrack(Number(itemData.track.tlid))' "$TRACK"
if grep -Eq '\broot\.|queueView\.' "$ALBUM" "$TRACK"; then
    echo 'Unexpected parent-local reference in extracted Mopidy queue-row components' >&2
    exit 1
fi

source "$ROOT/tests/lib/assertions.sh"
qsw_assert_delimiter_balance "$ALBUM" "test_mopidy_queue_row_components delimiter balance"
qsw_assert_delimiter_balance "$TRACK" "test_mopidy_queue_row_components delimiter balance"
printf 'test_mopidy_queue_row_components: OK\n'
