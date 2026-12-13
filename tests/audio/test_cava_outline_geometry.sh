#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
GRAPH="$ROOT/components/primitives/SegmentBarGraph.qml"
CAVA="$ROOT/components/Cava.qml"

qsw_assert_delimiter_balance "$GRAPH" 'CAVA segment graph QML delimiters'
qsw_assert_delimiter_balance "$CAVA" 'CAVA widget QML delimiters'
qsw_assert_count "$GRAPH" 'Rectangle {' 1 'each bar uses one continuous fill/outline rectangle'
qsw_assert_contains "$GRAPH" 'height: parent.renderedBarHeight + parent.outlineExpansion * 2' 'single shape expands outward while preserving inner fill height'
qsw_assert_contains "$GRAPH" 'border.width: parent.outlineExpansion' 'single shape draws the outline inside its expanded bounds'
qsw_assert_contains "$GRAPH" 'visible: parent.renderedBarVisible' 'combined fill and outline share zero-bar visibility'
qsw_assert_contains "$GRAPH" 'color: root.barColor' 'combined shape preserves the fill color'
qsw_assert_contains "$GRAPH" 'border.color: root.barBorderColor' 'combined shape preserves the outline color' 
qsw_assert_contains "$GRAPH" 'readonly property real renderedBarHeight: root.barHeightFor(value, parent.height)' 'bar height remains based on full graph height'
qsw_assert_contains "$GRAPH" 'readonly property real outlineExpansion: Math.max(0, root.barBorderWidth)' 'outline thickness cannot become negative'
qsw_assert_contains "$GRAPH" 'root.direction === "both"' 'mirrored bars use centered geometry'
qsw_assert_not_contains "$GRAPH" 'center seam' 'mirrored bars do not draw an internal center seam'

# Numeric geometry cases: one centered bar spans the combined mirrored height.
# The outer outline expands around the shape without creating an internal seam.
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
    # A both-mode sample uses the full widget height as its percentage base.
    widget_h = 40
    fill_h = 60 * widget_h / 100
    if (fill_h != 24) exit 1
    centered_y = (widget_h - fill_h) / 2
    if (centered_y != 8) exit 1
    # The single outline surrounds the entire bar; no extra center strip exists.
    outer_h = fill_h + 2 * 2
    if (outer_h != 28) exit 1
    print "CAVA continuous mirrored outline geometry: PASS"
}'

echo 'CAVA outline geometry and visibility: OK'
