#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
VOLUMES="$ROOT/components/Volumes.qml"
CHECK="$ROOT/CHECK.sh"
for needle in \
  'property bool streamsExpanded: Config.volumeShowStreams' \
  'readonly property int effectiveStreamCount: streamsExpanded ? streamCount : 0' \
  'height: root.streamsExpanded ? root.streamListViewportTargetHeight : 0' \
  'acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton' \
  'root.streamsExpanded = !root.streamsExpanded' \
  $'function onVolumeShowStreamsChanged() {\n            root.streamsExpanded = Config.volumeShowStreams'; do
  qsw_assert_contains "$VOLUMES" "$needle" "Volume right-click stream toggle: $needle"
done
qsw_assert_contains "$CHECK" 'run_test "$ROOT/tests/audio/test_volume_right_click_stream_toggle.sh"' 'volume toggle test is registered'
printf 'Volume right-click stream toggle: OK\n'
