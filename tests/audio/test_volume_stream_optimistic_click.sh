#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export QSW_TEST_ROOT="$ROOT"
VOLUMES="$ROOT/components/Volumes.qml"
CHECK="$ROOT/CHECK.sh"
for file in "$VOLUMES" "$CHECK"; do
    test -f "$file" || { echo "Volume stream optimistic-click test: missing $file" >&2; exit 1; }
done

source "$ROOT/tests/lib/assertions.sh"
checks=(
  'property var streamPendingValues: ({})'
  'pending[String(id)] = { value: next, until: Date.now() + 2000 }'
  '"stream", String(next), String(id)'
  'value: root.clampVolume(streamColumn.displayedValue)'
  'Math.abs(Number(backendValue) - Number(pending.value)) <= 0.5'
  'Number(current[key]?.until ?? 0) > now'
  'const current = streamColumn.displayedValue'
  'root.applyStreamVolume(modelData.num, streamColumn.dragValue)'
)
labels=(
  'Pending targets live outside delegates'
  'Requested stream level is stored optimistically'
  'Stream command retains original stream id'
  'Track renders pending target'
  'Backend confirmation clears pending target'
  'Pending target expires'
  'Wheel changes build from displayed value'
  'Click release applies final drag target'
)
for i in "${!checks[@]}"; do qsw_assert_contains "$VOLUMES" "${checks[$i]}" "${labels[$i]}"; done
qsw_assert_not_contains "$VOLUMES" 'onPendingVolumeChanged' 'Pending-volume binding loop must stay absent'
qsw_assert_contains "$CHECK" 'test_volume_stream_optimistic_click.sh' 'Volume stream test registered'
