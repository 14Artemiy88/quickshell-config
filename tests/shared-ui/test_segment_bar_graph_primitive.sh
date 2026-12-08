#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
PRIMITIVE="$ROOT/components/primitives/SegmentBarGraph.qml"
CPU_GRAPH="$ROOT/components/CpuGraph.qml"
FLOW_PRIMITIVE="$ROOT/components/primitives/FlowingSegmentBarGraph.qml"
CAVA="$ROOT/components/Cava.qml"
for file in "$PRIMITIVE" "$FLOW_PRIMITIVE" "$CPU_GRAPH" "$CAVA"; do
  [[ -f "$file" ]] || { printf 'Missing segment graph input: %s\n' "$file" >&2; exit 1; }
  qsw_assert_delimiter_balance "$file" "${file##*/} delimiter balance"
done

qsw_assert_contains "$PRIMITIVE" 'property var valuesModel: null' 'segment graph model input'
qsw_assert_contains "$PRIMITIVE" 'property int barCount:' 'segment graph bar count'
qsw_assert_contains "$PRIMITIVE" 'property real slotWidth: 0' 'segment graph slot width'
qsw_assert_contains "$PRIMITIVE" 'property real barWidthRatio: 0' 'segment graph width ratio'
qsw_assert_contains "$PRIMITIVE" 'property string direction: "up"' 'segment graph direction'
qsw_assert_contains "$PRIMITIVE" 'Math.max(1, Math.min(availableHeight, percent * availableHeight / 100))' 'segment graph bar height clamp'
qsw_assert_contains "$CPU_GRAPH" 'Config.cpuGraphMode === "both"' 'CPU both-region mode'
qsw_assert_contains "$CPU_GRAPH" 'Config.cpuGraphMode === "top"' 'CPU top-region mode'
qsw_assert_contains "$CPU_GRAPH" 'Config.cpuGraphMode === "bottom"' 'CPU bottom-region mode'
qsw_assert_contains "$CAVA" 'Config.cavaMode === "both"' 'CAVA both-region mode'
qsw_assert_contains "$CAVA" 'Config.cavaMode === "top"' 'CAVA top-region mode'
qsw_assert_contains "$CAVA" 'Config.cavaMode === "bottom"' 'CAVA bottom-region mode'

qsw_assert_count "$CPU_GRAPH" 'Primitives.FlowingSegmentBarGraph {' 4 'CPU graph has four flowing render regions'
qsw_assert_count "$CAVA" 'Primitives.SegmentBarGraph {' 4 'CAVA has four shared segment render regions'
for file in "$CPU_GRAPH" "$CAVA"; do
  if grep -Eq '^[[:space:]]*(Repeater|Rectangle)[[:space:]]*\{' "$file"; then
    printf 'FAIL: %s still duplicates the bar repeater/rectangle renderer\n' "${file##*/}" >&2; exit 1
  fi
done
for file in "$PRIMITIVE" "$FLOW_PRIMITIVE"; do
  qsw_assert_count "$file" 'Repeater {' 1 "${file##*/} owns one Repeater"
done
qsw_assert_count "$PRIMITIVE" 'Rectangle {' 2 'segment graph separates bar fill and outline renderers'
qsw_assert_count "$FLOW_PRIMITIVE" 'Rectangle {' 1 'flowing graph keeps one Rectangle renderer'
qsw_assert_contains "$PRIMITIVE" 'model: root.valuesModel' 'segment graph uses role-based model binding'
qsw_assert_contains "$PRIMITIVE" 'required property real value' 'segment graph requires a value role'
qsw_assert_contains "$PRIMITIVE" 'root.barHeightFor(value, parent.height)' 'segment graph calculates normalized bar height'
qsw_assert_contains "$PRIMITIVE" 'root.spacing' 'segment graph applies configurable spacing'
qsw_assert_count "$CAVA" 'valuesModel: cavaValuesModel' 4 'all CAVA regions share one incremental model'
qsw_assert_contains "$FLOW_PRIMITIVE" 'CpuGraphData.buildFlowFrame' 'flowing graph builds continuous frames'
qsw_assert_contains "$FLOW_PRIMITIVE" 'Easing.Linear' 'flowing graph keeps linear sample timing'

printf 'CPU graph uses flowing renderer; CAVA uses shared incremental segment-bar model: OK\n'
