#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
HANDLE="$ROOT/components/primitives/DragReorderHandle.qml"
SORT="$ROOT/components/settings/primitives/SettingsSortOrder.qml"
NETWORK="$ROOT/components/settings/sections/SettingsNetworkSection.qml"
HELPERS="$ROOT/js/utils/DragReorder.js"
source "$ROOT/tests/lib/assertions.sh"

qsw_assert_contains "$HANDLE" 'property bool dropOnRowTarget: false' 'shared handle exposes opt-in row drop behavior'
qsw_assert_contains "$HANDLE" 'function rowDropDestinationAt(pointer)' 'shared handle resolves direct row targets'
qsw_assert_contains "$HANDLE" 'var rowDestination = root.rowDropDestinationAt(pointer)' 'row hit testing precedes gap selection'
qsw_assert_contains "$HANDLE" 'DragReorder.nearestRowDropDestination(' 'compact row selection uses deterministic center-based targeting'
qsw_assert_contains "$HELPERS" 'function nearestRowDropDestination(sourceIndex, rowGeometries, pointerX, pointerY, horizontalSlop)' 'shared helper resolves row targets by center'
qsw_assert_contains "$HELPERS" 'bestDistance < sourceDistance' 'compact row target wins after pointer crosses the row midpoint'
qsw_assert_contains "$HANDLE" 'root.updateDropTarget(root.lastDragSceneX, root.lastDragSceneY)' 'release re-resolves the final pointer position before committing'
qsw_assert_contains "$HANDLE" 'root.setDropTarget(rowDestination, true, "slot")' 'row target updates the final drop index'
qsw_assert_contains "$SORT" 'dropOnRowTarget: true' 'settings sort order accepts drops on destination rows'
qsw_assert_contains "$SORT" 'property var moveHandler: null' 'sort primitive exposes direct commit callback'
qsw_assert_contains "$SORT" 'root.moveHandler(from, to, next.slice(0))' 'sort primitive invokes the direct commit callback with indices'
qsw_assert_contains "$SORT" 'root.reordered(next)' 'sort primitive also emits the reordered identity list'
qsw_assert_contains "$NETWORK" 'Config.networkUploadFirst = uploadFirst' 'network section persists the resulting order'
qsw_assert_contains "$HELPERS" 'function rowDropDestination(sourceIndex, targetIndex, count)' 'row target mapping is shared and testable'
qsw_assert_delimiter_balance "$HANDLE" 'DragReorderHandle QML delimiter balance'
qsw_assert_delimiter_balance "$SORT" 'SettingsSortOrder QML delimiter balance'
printf 'Drag reorder direct row drop target: OK\n'
