#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
HANDLE="$ROOT/components/primitives/DragReorderHandle.qml"
QUEUE="$ROOT/components/mopidy/MopidyQueueTrackRow.qml"
PLAYLIST="$ROOT/components/mopidy/MopidyPlaylistContents.qml"
CHECK="$ROOT/CHECK.sh"
source "$ROOT/tests/lib/assertions.sh"
for file in "$HANDLE" "$QUEUE" "$PLAYLIST" "$CHECK"; do
    [[ -s "$file" ]] || { printf 'Mopidy drag tooltip: missing %s\n' "$file" >&2; exit 1; }
done
qsw_assert_contains "$HANDLE" 'property bool toolTipEnabled: true' 'drag handle keeps tooltip enabled by default for other contexts'
qsw_assert_contains "$HANDLE" 'visible: root.toolTipEnabled && hoverHandler.hovered && !dragHandler.active' 'shared drag hint obeys opt-out and hides during drag'
qsw_assert_contains "$HANDLE" 'SettingsPrimitives.SettingsToolTip {' 'drag hint uses shared tooltip styling'
qsw_assert_contains "$QUEUE" 'toolTipEnabled: false' 'Mopidy queue drag icon has no tooltip'
qsw_assert_contains "$PLAYLIST" 'toolTipEnabled: false' 'Mopidy playlist drag icon has no tooltip'
qsw_assert_contains "$QUEUE" 'onReorderRequested:' 'queue reorder action remains connected'
qsw_assert_contains "$PLAYLIST" 'onReorderRequested:' 'playlist reorder action remains connected'
qsw_assert_delimiter_balance "$HANDLE" 'drag handle delimiters'
qsw_assert_delimiter_balance "$QUEUE" 'Mopidy queue row delimiters'
qsw_assert_delimiter_balance "$PLAYLIST" 'Mopidy playlist delimiters'
if rg -n 'ToolTip\.(visible|text|delay)' "$ROOT/components/mopidy" --glob '*.qml'; then
    echo 'Legacy native ToolTip declarations remain in Mopidy components' >&2
    exit 1
fi
registered="$(grep -Fxc 'run_test "$ROOT/tests/mopidy/test_mopidy_drag_handles_no_tooltip.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || { echo 'Mopidy drag tooltip test must be registered exactly once' >&2; exit 1; }
printf 'Mopidy drag handles without tooltip: OK\n'
