#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
MAIN="$ROOT/components/mopidy/Mopidy.qml"
LIBRARY="$ROOT/components/mopidy/MopidyLibraryView.qml"
VIEW="$ROOT/components/mopidy/MopidyPlaylistContents.qml"
grep -Fq 'MopidyWidgets.MopidyPlaylistContents {' "$LIBRARY"
grep -Fq 'controller: libraryRoot.controller' "$LIBRARY"
if grep -Fq 'controller: controller' "$LIBRARY"; then echo 'Self-referential controller binding in MopidyLibraryView.qml' >&2; exit 1; fi
grep -Fq 'readonly property bool playlistContentMoveBusy: playlistContentMoveProcess.running' "$MAIN"
grep -Fq 'property var controller' "$VIEW"
grep -Fq 'model: controller.playlistItems' "$VIEW"
grep -Fq 'Primitives.DragReorderHandle {' "$VIEW"
grep -Fq 'reorderAdapter: playlistReorderAdapter' "$VIEW"
grep -Fq 'itemIndex: index' "$VIEW"
grep -Fq 'dropIndicatorHost: playlistItemsView' "$VIEW"
grep -Fq 'controller.setPlaylistContentReorderDragging(dragging, playlistContentReorderHandle)' "$VIEW"
grep -Fq 'controller.movePlaylistItem(fromIndex, toIndex, modelData.name, modelData.uri)' "$VIEW"
grep -Fq 'refreshDropTargetForLayoutChange()' "$VIEW"
if grep -Fq 'Primitives.MoveArrowButton {' "$VIEW"; then echo 'Mopidy playlist rows still use the legacy up/down arrows' >&2; exit 1; fi
grep -Fq 'controller.removePlaylistItem(index, modelData.name)' "$VIEW"
grep -Fq 'controller.addPlaylistItem(modelData.uri, modelData.name)' "$VIEW"
grep -Fq '!controller.playlistContentMoveBusy' "$VIEW"
if grep -Eq '\broot\.|playlistContentMoveProcess' "$VIEW"; then echo 'Unexpected parent-local reference in MopidyPlaylistContents.qml' >&2; exit 1; fi
source "$ROOT/tests/lib/assertions.sh"
qsw_assert_delimiter_balance "$VIEW" 'Mopidy playlist contents component delimiter balance'
echo 'Mopidy playlist contents component: OK'
