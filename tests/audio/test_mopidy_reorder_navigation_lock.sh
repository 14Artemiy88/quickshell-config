#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MAIN="$ROOT/components/mopidy/Mopidy.qml"
LIBRARY="$ROOT/components/mopidy/MopidyLibraryView.qml"
PLAYLIST="$ROOT/components/mopidy/MopidyPlaylistContents.qml"

source "$ROOT/tests/lib/assertions.sh"
MAIN="$ROOT/components/mopidy/Mopidy.qml"
LIBRARY="$ROOT/components/mopidy/MopidyLibraryView.qml"
PLAYLIST="$ROOT/components/mopidy/MopidyPlaylistContents.qml"
qsw_assert_regex_count "$MAIN" 'readonly property bool reorderInteractionLocked:[^\n]*queueReorderPending[^\n]*queueReorderDragging' 1 'reorder lock includes live queue pending/dragging state'
for token in playlistContentMoveBusy 'playlistContentMoveUri.length > 0' playlistContentReorderDragging; do
  qsw_assert_section_contains "$MAIN" 'readonly property bool reorderInteractionLocked:' 'function updateStickyAlbum' "$token" "reorder lock includes $token"
done
for name in toggleSearch openPlaylistAddMode openBrowseRoot browseUriAt browseBack closeLibraryBrowserToQueue showSearch showBrowse showPlaylists loadPlaylists openPlaylist backToPlaylists resetToInitialScreen switchPlaylist addPlaylist addPlaylistItem openCreatePlaylistDialog openRenamePlaylistDialog openDeletePlaylistDialog openDeletePlaylistFromListDialog submitPlaylistDialog addBrowseFolder addSearchResult; do
  qsw_assert_function_contains "$MAIN" "$name" 'reorderInteractionLocked' "$name refuses context changes during reorder"
done
qsw_assert_function_not_contains "$MAIN" movePlaylistItem 'root.reorderInteractionLocked' 'active drag callback may commit before draggingChanged(false)'
for token in 'root.playlistContentMoveUri = moveUri' 'expectedOrder[from] !== String(expectedUri)' 'from === to'; do qsw_assert_function_contains "$MAIN" movePlaylistItem "$token" "movePlaylistItem validates $token"; done
for token in 'var moveUri = String(root.playlistContentMoveUri' 'root.playlistContentMoveUri = ""' 'root.playlistUri === moveUri' '"items", moveUri'; do qsw_assert_section_contains "$MAIN" 'id: playlistContentMoveProcess' 'Process {' "$token" "playlist move completion remains bound to source URI: $token"; done
qsw_assert_contains "$LIBRARY" 'enabled: !controller.reorderInteractionLocked' 'library navigation buttons disabled while reorder is locked'
qsw_assert_contains "$LIBRARY" 'enabledState: !controller.browseBusy && !controller.playlistsBusy' 'library navigation retains busy-state gating'
qsw_assert_contains "$PLAYLIST" 'interactionEnabled: !controller.playlistContentMoveBusy' 'playlist row delete action disabled while move is pending'
echo 'Mopidy async reorder navigation locking and playlist-context isolation: OK'