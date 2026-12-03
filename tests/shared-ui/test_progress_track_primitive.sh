#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export QSW_TEST_ROOT="$ROOT"
PRIMITIVE="$ROOT/components/primitives/ProgressTrack.qml"
METRIC="$ROOT/components/MetricBar.qml"
TOP_APPS="$ROOT/components/TopApps.qml"
VOLUMES="$ROOT/components/Volumes.qml"
for f in "$PRIMITIVE" "$METRIC" "$TOP_APPS" "$VOLUMES"; do
    test -f "$f" || { echo "ProgressTrack primitive: missing $f" >&2; exit 1; }
done

grep -Fq 'property real value: 0' "$PRIMITIVE"
grep -Fq 'property color fillColor:' "$PRIMITIVE"
grep -Fq 'property color trackColor:' "$PRIMITIVE"
grep -Fq 'property string direction: "leftToRight"' "$PRIMITIVE"
grep -Fq 'Math.max(0, Math.min(100, v))' "$PRIMITIVE"
grep -Fq 'root.direction === "rightToLeft"' "$PRIMITIVE"
grep -Fq 'root.direction === "bottomToTop"' "$PRIMITIVE"
grep -Fq 'Primitives.ProgressTrack {' "$METRIC"
grep -Fq 'Primitives.ProgressTrack {' "$TOP_APPS"
grep -Fq 'Primitives.ProgressTrack {' "$VOLUMES"

source "$ROOT/tests/lib/assertions.sh"
qsw_assert_count "$PRIMITIVE" 'property real value: 0' 1
qsw_assert_contains "$PRIMITIVE" 'property color fillColor:'
qsw_assert_contains "$PRIMITIVE" 'property color trackColor:'
qsw_assert_contains "$PRIMITIVE" 'property string direction: "leftToRight"'
qsw_assert_contains "$PRIMITIVE" 'Math.max(0, Math.min(100, v))'
qsw_assert_contains "$PRIMITIVE" 'root.direction === "rightToLeft"'
qsw_assert_contains "$PRIMITIVE" 'root.direction === "bottomToTop"'
qsw_assert_count "$METRIC" 'Primitives.ProgressTrack {' 2 'MetricBar uses shared horizontal and vertical tracks'
qsw_assert_count "$TOP_APPS" 'Primitives.ProgressTrack {' 1 'TopApps uses shared relative-use track'
qsw_assert_count "$PRIMITIVE" 'Rectangle {' 2 'ProgressTrack owns track and fill rectangles'
qsw_assert_count "$VOLUMES" 'Primitives.ProgressTrack {' 2 'Volumes uses shared tracks'
qsw_assert_not_contains "$METRIC" 'id: horizontalTrack' 'MetricBar retains no duplicate horizontal renderer'
qsw_assert_not_contains "$METRIC" 'id: verticalTrack' 'MetricBar retains no duplicate vertical renderer'
qsw_assert_not_contains "$TOP_APPS" 'width: parent.width * appRow.relativeUsage' 'TopApps no longer owns a duplicate bar renderer'
qsw_assert_not_contains "$VOLUMES" 'Rectangle {' 'Volumes no longer owns a duplicate rectangle renderer'
mouse_area_count="$(grep -Ec 'MouseArea[[:space:]]*\{' "$VOLUMES")"
[[ "$mouse_area_count" -ge 2 ]] || { echo 'Volumes must retain at least two drag/wheel mouse areas' >&2; exit 1; }
qsw_assert_contains "$VOLUMES" 'root.applyMainVolume(root.mainDragValue, true)'
qsw_assert_contains "$VOLUMES" 'root.applyStreamVolume(modelData.num, streamColumn.dragValue)'
qsw_assert_contains "$VOLUMES" 'onWheel: wheel =>'

echo 'ProgressTrack primitive test: OK'
