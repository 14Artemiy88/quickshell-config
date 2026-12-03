#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { echo "Graph lazy mode instantiation: FAIL: $*" >&2; exit 1; }

source "$ROOT/tests/lib/assertions.sh"
CPU="$ROOT/components/CpuGraph.qml"; CAVA="$ROOT/components/Cava.qml"
PRIMITIVE="$ROOT/components/primitives/SegmentBarGraph.qml"
FLOW="$ROOT/components/primitives/FlowingSegmentBarGraph.qml"
for item in "$CPU|CpuGraph|cpuGraphMode" "$CAVA|Cava|cavaMode"; do
  IFS='|' read -r source name mode <<< "$item"
  qsw_assert_count "$source" 'Loader {' 1 "$name has exactly one active-mode Loader"
  qsw_assert_contains "$source" "sourceComponent: Config.$mode === \"both\" ? bothModeComponent" "$name Loader selects its both-mode component"
  qsw_assert_contains "$source" "Config.$mode === \"top\" ? topModeComponent" "$name Loader selects its top-mode component"
  qsw_assert_contains "$source" "Config.$mode === \"bottom\" ? bottomModeComponent" "$name Loader selects its bottom-mode component"
  qsw_assert_regex_count "$source" "visible[[:space:]]*:[[:space:]]*Config\\.$mode" 0 "$name no longer constructs all hidden mode trees"
  for spec in 'bothModeComponent|2' 'topModeComponent|1' 'bottomModeComponent|1'; do
    IFS='|' read -r component expected <<< "$spec"
    if [[ "$name" == CpuGraph ]]; then needle='Primitives.FlowingSegmentBarGraph {'; else needle='Primitives.SegmentBarGraph {'; fi
    qsw_assert_ancestor_object_count "$source" 'Component' "id: $component" "$needle" "$expected" "$name $component renderer count"
  done
done
for token in 'Behavior on graphVisibilityProgress' 'active: root.graphShouldBeVisible || cavaGraphMorph.normalizedProgress > 0.001'; do qsw_assert_contains "$CAVA" "$token" "CAVA exit lifecycle: $token"; done
for token in 'NumberAnimation' 'Easing.Linear'; do qsw_assert_contains "$FLOW" "$token" "CPU history flowing renderer: $token"; done
qsw_assert_contains "$PRIMITIVE" 'root.barCount > 0' 'slot widths use the requested bar count'
qsw_assert_contains "$PRIMITIVE" '(barRow.width - (root.barCount - 1) * root.spacing) / root.barCount' 'slot width formula is based on requested bar count'
qsw_assert_not_contains "$PRIMITIVE" 'root.values.length - 1' 'sample-length-based slot calculation is removed'
echo 'Graph lazy mode instantiation: OK'
echo 'Active graph renderers: CPU graph 2 in both mode / 1 in one-sided modes; CAVA 2 / 1.'