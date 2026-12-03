#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
TAB="$ROOT/components/settings/primitives/SettingsTabBase.qml"
for fragment in \
  'readonly property real visualBorderWidth:' \
  'anchors.margins: root.selected ? root.visualBorderWidth : 0' \
  'radius: Math.max(0, Config.scaledCornerRadius(root.cornerRadius) - (root.selected ? root.visualBorderWidth : 0))' \
  'border.width: root.visualBorderWidth' \
  'readonly property real visualBorderWidth: root.activeFocus ? 1' \
  'property color selectedBackground: "transparent"' \
  'property color selectedTextColor: Config.text' \
  'property bool boldWhenSelected: false' \
  'property color persistentSelectedBackground: "transparent"' \
  'property color normalBackground: "transparent"' \
  'color: root.persistentSelectionActive ? root.persistentSelectedBackground' \
  'color: root.selected ? root.effectiveSelectedTextColor : root.normalTextColor' \
  'root.persistentSelectionActive ? root.persistentSelectedBackground' \
  'property bool persistentSelectionHighlight: false' \
  'readonly property bool persistentSelectionActive: root.persistentSelectionHighlight && root.selected' \
  'color: "transparent"'; do
  qsw_assert_contains "$TAB" "$fragment" "Selected tab appearance contract: $fragment"
done
rect_count=$(grep -Ec 'Rectangle[[:space:]]*\{' "$TAB")
[[ "$rect_count" -ge 2 ]] || { echo 'selected outline needs at least two rectangles' >&2; exit 1; }
printf 'Selected tab uses transparent surfaces, persistent text treatment and a one-pixel outline: OK\n'
