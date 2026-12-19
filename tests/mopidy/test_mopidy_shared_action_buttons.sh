#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LIBRARY="$ROOT/components/mopidy/MopidyLibraryView.qml"
CONTENTS="$ROOT/components/mopidy/MopidyPlaylistContents.qml"
DIALOG="$ROOT/components/mopidy/MopidyPlaylistDialog.qml"
TEXT_BUTTON="$ROOT/components/primitives/StyledTextButton.qml"
SURFACE="$ROOT/components/primitives/HoverButtonSurface.qml"
HOVER_ICON="$ROOT/components/mopidy/MopidyHoverIcon.qml"
for file in "$LIBRARY" "$CONTENTS" "$DIALOG" "$TEXT_BUTTON" "$SURFACE" "$HOVER_ICON"; do test -f "$file"; done

# Library mode tabs use the shared styled text action button.
test "$(grep -c 'Primitives.StyledTextButton {' "$LIBRARY")" -ge 3
grep -Fq 'text: "Папки"' "$LIBRARY"
grep -Fq 'text: "Плейлисты"' "$LIBRARY"
grep -Fq 'text: "Поиск"' "$LIBRARY"
grep -Fq 'onClicked: controller.showBrowse()' "$LIBRARY"
grep -Fq 'onClicked: controller.showPlaylists()' "$LIBRARY"
grep -Fq 'onClicked: controller.showSearch()' "$LIBRARY"

# Playlist create/add/rename/delete, search refresh, and dialog actions use shared primitives.
grep -Fq 'property color hoveredIconColor: "transparent"' "$HOVER_ICON"
grep -Fq 'hoveredIconColor: root.hoveredIconColor' "$HOVER_ICON"
grep -Fq 'property color hoveredIconColor: "transparent"' "$ROOT/components/primitives/HoverIconButton.qml"
grep -Fq 'MopidyWidgets.MopidyHoverIcon {' "$LIBRARY"
grep -Fq 'controller.openCreatePlaylistDialog()' "$LIBRARY"
grep -Fq 'controller.searchLibrary()' "$LIBRARY"
grep -Fq 'controller.browseBack()' "$LIBRARY"
grep -Fq 'controller.backToPlaylists()' "$LIBRARY"
test "$(grep -c 'Primitives.HoverButtonSurface {' "$LIBRARY")" -ge 3
grep -Fq 'controller.switchPlaylist(modelData.uri, modelData.name)' "$LIBRARY"
grep -Fq 'controller.addPlaylist(modelData.uri, modelData.name)' "$LIBRARY"
grep -Fq 'controller.openDeletePlaylistFromListDialog(modelData.uri, modelData.name)' "$LIBRARY"

grep -Fq 'MopidyWidgets.MopidyHoverIcon {' "$CONTENTS"
grep -Fq 'controller.openPlaylistAddMode()' "$CONTENTS"
grep -Fq 'controller.openRenamePlaylistDialog()' "$CONTENTS"
grep -Fq 'controller.openDeletePlaylistDialog()' "$CONTENTS"
grep -Fq 'Primitives.HoverButtonSurface {' "$CONTENTS"
grep -Fq 'controller.removePlaylistItem(index, modelData.name)' "$CONTENTS"
test "$(grep -c 'Primitives.StyledTextButton {' "$DIALOG")" -eq 2
grep -Fq 'controller.closePlaylistDialog()' "$DIALOG"
grep -Fq 'controller.submitPlaylistDialog()' "$DIALOG"
grep -Fq 'enabled: !controller.playlistManageBusy' "$DIALOG"

# StyledTextButton supports the configurable Mopidy hover modes without changing defaults.
grep -Fq 'property string hoverMode: "none"' "$TEXT_BUTTON"
grep -Fq 'width: root.availableWidth' "$TEXT_BUTTON"
grep -Fq 'height: root.availableHeight' "$TEXT_BUTTON"
grep -Fq 'property color hoverColor: Config.accent' "$TEXT_BUTTON"
grep -Fq 'root.hovered && root.hoverMode === "background"' "$TEXT_BUTTON"
grep -Fq 'root.hovered && root.hoverMode === "frame"' "$TEXT_BUTTON"
grep -Fq 'root.hovered && root.hoverMode === "text"' "$TEXT_BUTTON"

# Old duplicated mouse areas for the converted actions must not creep back in.
if grep -Eq 'browseTabMouse|playlistsTabMouse|searchTabMouse|backLibraryMouse|playlistCreateMouse|playlistAddTracksMouse|playlistRenameMouse|playlistDeleteMouse|playlistCancelMouse|playlistConfirmMouse|playlistListDeleteMouse|playlistSwitchMouse|playlistAddMouse|playlistContentDeleteMouse' "$LIBRARY" "$CONTENTS" "$DIALOG"; then
    echo 'A migrated Mopidy action still uses its old local MouseArea id' >&2
    exit 1
fi


source "$ROOT/tests/lib/assertions.sh"
qsw_assert_delimiter_balance "$LIBRARY" "test_mopidy_shared_action_buttons delimiter balance"
qsw_assert_delimiter_balance "$CONTENTS" "test_mopidy_shared_action_buttons delimiter balance"
qsw_assert_delimiter_balance "$DIALOG" "test_mopidy_shared_action_buttons delimiter balance"
qsw_assert_delimiter_balance "$TEXT_BUTTON" "test_mopidy_shared_action_buttons delimiter balance"
qsw_assert_delimiter_balance "$SURFACE" "test_mopidy_shared_action_buttons delimiter balance"
qsw_assert_delimiter_balance "$HOVER_ICON" "test_mopidy_shared_action_buttons delimiter balance"
printf 'test_mopidy_shared_action_buttons: OK\n'
