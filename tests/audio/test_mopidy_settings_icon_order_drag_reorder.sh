#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export QSW_TEST_ROOT="$ROOT"
SECTION="$ROOT/components/settings/sections/mopidy/SettingsMopidyIconsSection.qml"
QUEUE="$ROOT/components/mopidy/MopidyQueueTrackRow.qml"
PLAYLIST="$ROOT/components/mopidy/MopidyPlaylistContents.qml"

for file in "$SECTION" "$QUEUE" "$PLAYLIST"; do
    test -f "$file"
done

grep -Fq 'import "../../../primitives" as Primitives' "$SECTION"

source "$ROOT/tests/lib/assertions.sh"
qsw_assert_section_contains "$SECTION" 'Repeater {' 'SettingsButton {' 'Primitives.DragReorderHandle {' 'Mopidy icon-order shared drag handle'
qsw_assert_section_count "$SECTION" 'Repeater {' 'SettingsButton {' 'Primitives.DragReorderHandle {' 1 'one shared handle in icon-order repeater'
qsw_assert_section_contains "$SECTION" 'Repeater {' 'SettingsButton {' 'listRepeater: mopidyTopIconOrderRepeater' 'icon order list repeater binding'
qsw_assert_section_contains "$SECTION" 'Repeater {' 'SettingsButton {' 'onReorderRequested: function(fromIndex, toIndex)' 'icon order reorder callback'
qsw_assert_section_contains "$SECTION" 'Repeater {' 'SettingsButton {' 'orderColumn.moveItemTo(fromIndex, toIndex)' 'icon order model move'
# Queue tracks and playlist entries use backend-aware drag reorder. There are
# no runtime arrow controls left; legacy Config values remain only for old profiles.
grep -Fq 'Primitives.DragReorderHandle {' "$QUEUE"
grep -Fq 'controller.moveTrack(Number(itemData.track.tlid), toIndex)' "$QUEUE"
grep -Fq 'Primitives.DragReorderHandle {' "$PLAYLIST"
grep -Fq 'controller.movePlaylistItem(fromIndex, toIndex, modelData.name, modelData.uri)' "$PLAYLIST"
! grep -Fq 'Primitives.MoveArrowButton {' "$QUEUE"
! grep -Fq 'Primitives.MoveArrowButton {' "$PLAYLIST"
grep -Fq 'Порядок треков очереди и записей плейлистов меняется перетаскиванием' "$SECTION"
for legacy_key in mopidyMoveUpIcon mopidyMoveDownIcon mopidyShowMoveUpIcon mopidyShowMoveDownIcon; do
    grep -Fq "$legacy_key" "$ROOT/Config.qml" || { echo "missing legacy compatibility key $legacy_key" >&2; exit 1; }
done

echo 'Mopidy queue and playlist use backend-aware shared drag reorder: OK'
