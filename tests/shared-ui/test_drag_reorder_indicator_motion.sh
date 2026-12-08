#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
COMPONENT="$ROOT/components/primitives/DragReorderHandle.qml"
HELPER="$ROOT/js/utils/DragReorder.js"
source "$ROOT/tests/lib/assertions.sh"
for token in 'property Item dropIndicatorHost: null' 'root.dropIndicatorHost !== null' 'parent: root.dropIndicatorHost'; do qsw_assert_contains "$COMPONENT" "$token"; done
qsw_assert_section_contains "$COMPONENT" 'onActiveChanged:' 'onCentroidChanged:' 'root.setDropTarget(root.itemIndex, false)'
qsw_assert_section_not_contains "$COMPONENT" 'onActiveChanged:' 'onCentroidChanged:' 'root.updateDropTarget('
qsw_assert_section_contains "$COMPONENT" 'onActiveChanged:' 'onCentroidChanged:' 'root.dragStartSceneX = centroid.scenePosition.x'
qsw_assert_section_contains "$COMPONENT" 'onActiveChanged:' 'onCentroidChanged:' 'root.dragStartSceneY = centroid.scenePosition.y'
for token in 'function updateDropTargetAfterMovement(sceneX, sceneY)' 'Math.sqrt(dx * dx + dy * dy) < root.dragStartThreshold' 'property real dragStartThreshold: 6'; do qsw_assert_contains "$COMPONENT" "$token"; done
for prop in x y width height radius color 'border.width'; do qsw_assert_contains "$COMPONENT" "Behavior on $prop" "indicator $prop has animated transitions"; done
qsw_assert_count "$COMPONENT" 'NumberAnimation { duration: 160; easing.type: Easing.OutCubic }' 6
for token in 'ColorAnimation { duration: 160; easing.type: Easing.OutCubic }' 'property bool dropOnRowTarget: false' 'function rowDropDestinationAt(pointer)' 'DragReorder.nearestRowDropDestination(' 'function insertionSlotGeometry(destination)' 'function listLayoutSpacing()' 'var spacing = root.listLayoutSpacing()' 'DragReorder.insertionGapCenter(' 'property bool dragPointerLeftSourceRow: false' 'property real sourceRowExitPadding: 5' 'function pointerInsideSourceRow(sceneX, sceneY)' 'if (root.pointerInsideSourceRow(sceneX, sceneY))' 'root.dragPointerLeftSourceRow = true' 'DragReorder.pointerInsideSourceRow(' 'DragReorder.nearestInsertionSlot(slotPositions, pointer.y)' 'geometry.centerY' 'function sourceAdjacentGapGeometry(edge)' 'sourceAdjacentNoopDestination(' 'id: dropIndicator' 'height: root.dropIndicatorHeight' 'radius: root.dropIndicatorRadius' 'color: root.dropIndicatorFill' 'border.width: root.dropIndicatorBorderWidth' 'root.dropIndicatorHeight = sourceGeometry.height' 'root.dropIndicatorHeight = 2' 'root.dropIndicatorFill = Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.09)' 'root.dropIndicatorFill = Config.accent' 'root.dropIndicatorBorderWidth = 1' 'root.dropIndicatorBorderWidth = 0' 'var topLeft = candidate.mapToItem(root.dropIndicatorHost, 0, 0)'; do qsw_assert_contains "$COMPONENT" "$token"; done
qsw_assert_not_contains "$COMPONENT" 'dropSlotHysteresis'
qsw_assert_not_contains "$COMPONENT" 'id: sourceDropHighlight' 'source frame and insertion line use one morphing shape'
qsw_assert_contains "$HELPER" 'function nearestRowDropDestination(sourceIndex, rowGeometries, pointerX, pointerY, horizontalSlop)'
qsw_assert_contains "$HELPER" 'if (destination < source)'
qsw_assert_not_contains "$HELPER" 'if (destination <= source)'
qsw_assert_contains "$HELPER" 'destination + 1 < length'
qsw_assert_contains "$HELPER" 'function pointerInsideSourceRow(sourceTop, sourceHeight, pointerY, padding)'
qsw_assert_contains "$HELPER" 'return y >= top - inset && y <= top + height + inset'
printf 'Drag reorder current-item no-op highlight: OK\n'
