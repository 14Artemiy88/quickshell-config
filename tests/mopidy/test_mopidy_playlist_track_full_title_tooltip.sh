#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
VIEW="$ROOT/components/mopidy/MopidyPlaylistContents.qml"
PRIMITIVE="$ROOT/components/settings/primitives/SettingsToolTip.qml"
CHECK="$ROOT/CHECK.sh"
source "$ROOT/tests/lib/assertions.sh"

for file in "$VIEW" "$PRIMITIVE" "$CHECK"; do
    [[ -s "$file" ]] || { printf 'Mopidy playlist title tooltip: missing %s\n' "$file" >&2; exit 1; }
done
qsw_assert_contains "$VIEW" 'import "../settings/primitives" as SettingsPrimitives' 'Mopidy playlist imports the shared Settings tooltip primitive'
qsw_assert_contains "$VIEW" 'id: playlistTrackTitle' 'track title has a stable tooltip anchor'
qsw_assert_contains "$VIEW" 'SettingsPrimitives.SettingsToolTip {' 'playlist uses the shared tooltip primitive'
qsw_assert_contains "$VIEW" 'parent: playlistTrackTitle' 'tooltip is anchored to the track title'
qsw_assert_contains "$VIEW" 'visible: playlistItemMouse.containsMouse && !controller.playlistContentReorderDragging' 'tooltip follows row hover and hides during drag'
qsw_assert_contains "$VIEW" 'text: modelData.name || "Без названия"' 'tooltip displays the full original track title'
qsw_assert_contains "$VIEW" 'delay: 450' 'tooltip uses the shared primitive default delay'
qsw_assert_contains "$VIEW" 'acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton' 'existing playlist mouse actions remain available'
qsw_assert_contains "$VIEW" 'onClicked: function(mouse)' 'existing playlist click handler remains installed'
qsw_assert_delimiter_balance "$VIEW" 'Mopidy playlist title tooltip component delimiters'
qsw_assert_delimiter_balance "$PRIMITIVE" 'shared Settings tooltip primitive delimiters'
registered="$(grep -Fxc 'run_test "$ROOT/tests/mopidy/test_mopidy_playlist_track_full_title_tooltip.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || { echo 'Mopidy playlist title tooltip test must be registered exactly once' >&2; exit 1; }
printf 'Mopidy playlist full-title tooltip: OK\n'
