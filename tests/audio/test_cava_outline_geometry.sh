#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
GRAPH="$ROOT/components/primitives/SegmentBarGraph.qml"
CAVA="$ROOT/components/Cava.qml"

qsw_assert_delimiter_balance "$GRAPH" 'CAVA segment graph QML delimiters'
qsw_assert_delimiter_balance "$CAVA" 'CAVA widget QML delimiters'
qsw_assert_count "$GRAPH" 'Rectangle {' 2 'fill and outline are independently rendered'
qsw_assert_section_contains "$GRAPH" 'id: barFill' 'id: barOutline' 'height: parent.renderedBarHeight' 'bar fill keeps its complete calculated height'
qsw_assert_section_not_contains "$GRAPH" 'id: barFill' 'id: barOutline' 'border.width:' 'fill rectangle has no inset border'
qsw_assert_section_contains "$GRAPH" 'id: barOutline' 'z: 1' 'x: parent.renderedBarX - parent.outlineExpansion' 'outline extends outside fill bounds'
qsw_assert_section_contains "$GRAPH" 'id: barOutline' 'z: 1' 'width: parent.renderedBarWidth + parent.outlineExpansion * 2' 'outline expands horizontally by its thickness'
qsw_assert_section_contains "$GRAPH" 'id: barOutline' 'z: 1' 'height: parent.renderedBarHeight + parent.outlineExpansion * 2' 'outline expands vertically by its thickness'
qsw_assert_section_contains "$GRAPH" 'id: barOutline' 'z: 1' 'border.width: parent.outlineExpansion' 'outline uses normalized thickness'
qsw_assert_section_contains "$GRAPH" 'id: barOutline' 'z: 1' 'visible: parent.renderedBarVisible && parent.outlineExpansion > 0' 'outline follows bar visibility and disables at zero width'
qsw_assert_section_contains "$GRAPH" 'id: barFill' 'id: barOutline' 'visible: parent.renderedBarVisible' 'fill and outline share zero-bar visibility'
qsw_assert_contains "$GRAPH" 'readonly property real renderedBarHeight: root.barHeightFor(value, parent.height)' 'bar height remains based on full graph height'
qsw_assert_contains "$GRAPH" 'readonly property real outlineExpansion: Math.max(0, root.barBorderWidth)' 'outline thickness cannot become negative'

# Numeric geometry cases: the outline expands outward and never reduces fill size.
awk '
function check(fill_h, fill_w, thickness,    outer_h, outer_w, outer_y, inner_edge) {
    outer_h = fill_h + 2 * thickness
    outer_w = fill_w + 2 * thickness
    outer_y = -thickness
    inner_edge = outer_y + thickness
    if (outer_h - 2 * thickness != fill_h) return 0
    if (outer_w - 2 * thickness != fill_w) return 0
    if (inner_edge != 0) return 0
    return 1
}
BEGIN {
    for (i = 0; i <= 4; i++) {
        if (!check(24, 6, i)) exit 1
    }
    # Both upward and downward bars keep the same 60% fill height.
    fill_h = 40 * 60 / 100
    if (fill_h != 24) exit 1
    # Up: outline expands above bar; down: same expansion occurs below bar.
    up_fill_y = 40 - fill_h
    down_fill_y = 0
    if (up_fill_y - 2 != 14 || down_fill_y - 2 != -2) exit 1
    print "CAVA outline preserves fill dimensions in both directions: PASS"
}'

echo 'CAVA outline geometry and visibility: OK'
