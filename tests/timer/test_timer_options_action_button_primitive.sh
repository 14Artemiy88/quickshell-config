#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OPTIONS="$ROOT/components/TimerOptions.qml"
PRIMITIVE="$ROOT/components/primitives/HoverIconButton.qml"
SURFACE="$ROOT/components/primitives/HoverButtonSurface.qml"

for file in "$OPTIONS" "$PRIMITIVE" "$SURFACE"; do test -f "$file"; done

grep -Fq 'import "primitives" as Primitives' "$OPTIONS"
grep -Fq 'delegate: Primitives.HoverIconButton {' "$OPTIONS"
grep -Fq 'model: root.actionIconItems' "$OPTIONS"
grep -Fq 'iconText: modelData.icon' "$OPTIONS"
grep -Fq 'iconSize: modelData.size' "$OPTIONS"
grep -Fq 'iconX: modelData.x' "$OPTIONS"
grep -Fq 'iconY: modelData.y' "$OPTIONS"
grep -Fq 'baseColor: String(modelData.color || "").trim().length > 0' "$OPTIONS"
grep -Fq 'root.displaySelection && root.displaySelection.color ? root.displaySelection.color : Config.text' "$OPTIONS"
! grep -Fq 'baseColor: root.displaySelection && root.displaySelection.color ? root.displaySelection.color : Config.text' "$OPTIONS"
grep -Fq 'iconFontFamily: Config.font' "$OPTIONS"
grep -Fq 'hoverMode: "none"' "$OPTIONS"
grep -Fq 'cursorShape: Qt.ArrowCursor' "$OPTIONS"
grep -Fq 'root.commentFile = root.selectedFile' "$OPTIONS"
grep -Fq 'root.commentText = root.selected ? String(root.selected.comment || "") : ""' "$OPTIONS"
grep -Fq 'root.commentMode = true' "$OPTIONS"
grep -Fq 'commentInput.forceActiveFocus(Qt.OtherFocusReason)' "$OPTIONS"
grep -Fq 'commentInput.selectAll()' "$OPTIONS"
grep -Fq '"/scripts/timer", modelData.id, root.selectedFile' "$OPTIONS"
grep -Fq 'Primitives.HoverButtonSurface {' "$PRIMITIVE"


source "$ROOT/tests/lib/assertions.sh"
for file in "$OPTIONS" "$PRIMITIVE" "$SURFACE"; do qsw_assert_delimiter_balance "$file" 'TimerOptions button QML delimiter balance'; done
qsw_assert_ancestor_object_not_contains "$OPTIONS" 'Primitives.HoverIconButton {' 'iconText: modelData.icon' 'MouseArea {' 'TimerOptions action delegate uses shared interaction surface'
qsw_assert_ancestor_object_not_contains "$OPTIONS" 'Primitives.HoverIconButton {' 'iconText: modelData.icon' 'Rectangle {' 'TimerOptions action delegate does not duplicate background surface'
qsw_assert_ancestor_object_not_contains "$OPTIONS" 'Primitives.HoverIconButton {' 'iconText: modelData.icon' 'Text {' 'TimerOptions action delegate does not duplicate text rendering'
qsw_assert_ancestor_object_count "$OPTIONS" 'Primitives.HoverIconButton {' 'iconText: modelData.icon' 'onClicked:' 1 'TimerOptions action delegate has one click handler'
qsw_assert_ancestor_object_contains "$OPTIONS" 'Primitives.HoverIconButton {' 'iconText: modelData.icon' 'modelData.id === "comment"' 'comment action route remains'
qsw_assert_ancestor_object_contains "$OPTIONS" 'Primitives.HoverIconButton {' 'iconText: modelData.icon' 'modelData.id === "duration"' 'duration action route remains'
qsw_assert_ancestor_object_contains "$OPTIONS" 'Primitives.HoverIconButton {' 'iconText: modelData.icon' 'else {' 'fallback action route remains'
printf 'TimerOptions configurable action icons use HoverIconButton: OK\n'
