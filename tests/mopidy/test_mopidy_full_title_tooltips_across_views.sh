#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
PRIMITIVE="$ROOT/components/settings/primitives/SettingsToolTip.qml"
QUEUE="$ROOT/components/mopidy/MopidyQueueTrackRow.qml"
FILES="$ROOT/components/mopidy/MopidyFileBrowser.qml"
LIBRARY="$ROOT/components/mopidy/MopidyLibraryView.qml"
ALBUM="$ROOT/components/mopidy/MopidyAlbumHeader.qml"
PLAYLIST="$ROOT/components/mopidy/MopidyPlaylistContents.qml"
CHECK="$ROOT/CHECK.sh"
source "$ROOT/tests/lib/assertions.sh"

for file in "$PRIMITIVE" "$QUEUE" "$FILES" "$LIBRARY" "$ALBUM" "$PLAYLIST" "$CHECK"; do
    [[ -s "$file" ]] || { printf 'Mopidy full-title tooltips: missing %s\n' "$file" >&2; exit 1; }
done

# The currently playing queue exposes the complete visible title, not its elided rendering.
qsw_assert_contains "$QUEUE" 'import "../settings/primitives" as SettingsPrimitives' 'queue row imports shared tooltip primitive'
qsw_assert_contains "$QUEUE" 'readonly property string fullTitleTooltipText:' 'queue row computes a complete tooltip string'
qsw_assert_contains "$QUEUE" 'SettingsPrimitives.SettingsToolTip {' 'queue row uses shared tooltip'
qsw_assert_contains "$QUEUE" 'visible: rowMouse.containsMouse && !controller.queueReorderDragging' 'queue tooltip follows row hover and hides during reorder'
qsw_assert_contains "$QUEUE" 'text: trackTextArea.fullTitleTooltipText' 'queue tooltip displays full track title'

# Files applies the same tooltip to folder and track entries, plus the current folder heading.
qsw_assert_contains "$FILES" 'id: browseFolderTitle' 'Files folder heading has tooltip anchor'
qsw_assert_contains "$FILES" 'visible: browseFolderTitleHover.hovered' 'Files folder heading tooltip follows hover'
qsw_assert_contains "$FILES" 'id: browseFolderHeaderRow' 'Files folder heading tooltip uses a stable layout anchor'
qsw_assert_contains "$FILES" 'parent: browseFolderHeaderRow' 'Files folder heading tooltip is not anchored to translated text'
qsw_assert_contains "$FILES" 'id: browseEntryTitle' 'Files entries have one shared title anchor'
qsw_assert_contains "$FILES" 'parent: browseRow' 'Files entry tooltip is anchored to the stable row instead of translated text'
qsw_assert_contains "$FILES" 'id: browseEntryTooltip' 'Files entry tooltip has a stable popup reference for row-specific placement'
qsw_assert_contains "$FILES" 'when: index === 0 && browseListView.atYBeginning' 'only the first visible entry gets a local top-edge placement adjustment'
qsw_assert_contains "$FILES" 'value: browseRow.height + Config.settingsUiSize(3)' 'first entry tooltip is placed just below its row to avoid the excessive top-edge flip gap'
qsw_assert_contains "$FILES" 'Binding {' 'Files applies a conditional position override without changing the tooltip primitive'
if grep -Fq 'Overlay.overlay' "$FILES"; then
    printf 'Files entry tooltip must not use window-overlay coordinates\n' >&2
    exit 1
fi
qsw_assert_contains "$FILES" 'visible: browseMouse.containsMouse && modelData.type !== "parent"' 'Files tooltip applies to folders and tracks, excluding parent-navigation row'
qsw_assert_contains "$FILES" 'text: modelData.name || "Без названия"' 'Files tooltip exposes complete entry name'

# Other Mopidy library views.
qsw_assert_contains "$LIBRARY" 'id: playlistListTitle' 'playlist list title has tooltip anchor'
qsw_assert_contains "$LIBRARY" 'visible: playlistMouse.containsMouse' 'playlist-name tooltip follows hover'
qsw_assert_contains "$LIBRARY" 'id: searchResultTitle' 'search result title has tooltip anchor'
qsw_assert_contains "$LIBRARY" 'visible: resultMouse.containsMouse' 'search result tooltip follows hover'
qsw_assert_contains "$ALBUM" 'visible: albumHovered' 'queue album heading tooltip follows hover'
qsw_assert_contains "$PLAYLIST" 'visible: playlistItemMouse.containsMouse && !controller.playlistContentReorderDragging' 'playlist track tooltip remains hidden during drag'
qsw_assert_contains "$PLAYLIST" 'visible: playlistContentHeaderHover.hovered && !controller.playlistContentMoveBusy' 'playlist header tooltip follows hover'

for file in "$QUEUE" "$FILES" "$LIBRARY" "$ALBUM" "$PLAYLIST" "$PRIMITIVE"; do
    qsw_assert_delimiter_balance "$file" "$(basename "$file") tooltip QML delimiters"
done
registered="$(grep -Fxc 'run_test "$ROOT/tests/mopidy/test_mopidy_full_title_tooltips_across_views.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || { echo 'Mopidy full-title tooltip test must be registered exactly once' >&2; exit 1; }
printf 'Mopidy full-title tooltips across views: OK\n'
