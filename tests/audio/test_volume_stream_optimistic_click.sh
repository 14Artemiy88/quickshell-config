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
  'function nextStreamPendingExpiryAt()'
  'function scheduleStreamPendingExpiry()'
  'onStreamPendingValuesChanged: root.scheduleStreamPendingExpiry()'
  'interval = Math.max(1, Math.ceil(next - Date.now()))'
  'repeat: false'
  'const current = streamColumn.displayedValue'
  'root.applyStreamVolume(modelData.num, streamColumn.dragValue)'
)
labels=(
  'Pending targets live outside delegates'
  'Requested stream level is stored optimistically'
  'Stream command retains original stream id'
  'Track renders pending target'
  'Backend confirmation clears pending target'
  'Pending target remains valid only until its deadline'
  'Next pending expiry is selected without polling'
  'Pending expiry timer is rescheduled on state change'
  'Pending map updates re-arm the timer'
  'One-shot timer uses the nearest deadline'
  'Expiry timer is non-repeating'
  'Wheel changes build from displayed value'
  'Click release applies final drag target'
)
for i in "${!checks[@]}"; do qsw_assert_contains "$VOLUMES" "${checks[$i]}" "${labels[$i]}"; done
qsw_assert_not_contains "$VOLUMES" 'onPendingVolumeChanged' 'Pending-volume binding loop must stay absent'
qsw_assert_section_contains "$VOLUMES" 'id: streamPendingExpiryTimer' 'Timer {' 'repeat: false' 'Stream pending expiry timer is one-shot'
qsw_assert_not_contains "$VOLUMES" 'interval: 100' 'Stream pending expiration must not use a 100 ms polling timer'
qsw_assert_contains "$CHECK" 'test_volume_stream_optimistic_click.sh' 'Volume stream test registered'
