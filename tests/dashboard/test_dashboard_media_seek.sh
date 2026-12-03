#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
DASHBOARD="$ROOT/components/Dashboard.qml"
PLAYER="$ROOT/components/Player.qml"
CONTROLS="$ROOT/scripts/player.d/controls.sh"
SHELL_SCRIPT="$ROOT/scripts/player_pausing"
qsw_assert_section_contains "$DASHBOARD" 'readonly property bool mediaSeekSupported:' 'function seekDashboardMediaToPercent(' 'Settings.player' 'Dashboard seek support settings gate'
for backend in '"deadbeef"' '"mopidy"' '"mpv"' '"org.telegram.desktop"' '"plasma-browser-integration"' '"spotify"'; do
    qsw_assert_section_contains "$DASHBOARD" 'readonly property bool mediaSeekSupported:' 'function seekDashboardMediaToPercent(' "$backend" "Seek backend $backend"
done
qsw_assert_section_contains "$DASHBOARD" 'function seekDashboardMediaToPercent(' '// The shared Player payload stores' 'root.mediaSeekSupported' 'Seek helper availability gate'
qsw_assert_section_contains "$DASHBOARD" 'function seekDashboardMediaToPercent(' '// The shared Player payload stores' 'typeof root.playerSource.seekToPercent !== "function"' 'Seek helper delegates to Player API'
qsw_assert_section_contains "$DASHBOARD" 'function seekDashboardMediaToPercent(' '// The shared Player payload stores' 'Math.max(0, Math.min(100, target))' 'Seek helper clamps target'
qsw_assert_section_contains "$DASHBOARD" 'function seekDashboardMediaToPercent(' '// The shared Player payload stores' 'root.playerSource.seekToPercent(' 'Seek helper calls Player API'
qsw_assert_section_contains "$PLAYER" 'function seekToPercent(percent) {' 'function requestSeek(percent) {' 'root.player.duration' 'Player seek requires duration'
qsw_assert_section_contains "$PLAYER" 'function seekToPercent(percent) {' 'function requestSeek(percent) {' 'root.player.player' 'Player seek requires selected source'
qsw_assert_section_contains "$PLAYER" 'function seekToPercent(percent) {' 'function requestSeek(percent) {' 'root.requestSeek(' 'Player seek uses shared request path'
qsw_assert_section_contains "$PLAYER" 'function seekToPercent(percent) {' 'function requestSeek(percent) {' 'return false' 'Player seek rejects invalid state'
qsw_assert_section_contains "$PLAYER" 'function seekToPercent(percent) {' 'function requestSeek(percent) {' 'return true' 'Player seek accepts valid state'
qsw_assert_section_contains "$PLAYER" 'function requestSeek(percent) {' 'readonly property real playerProgressHeight:' 'pendingSeekPercent' 'Optimistic seek target'
qsw_assert_section_contains "$PLAYER" 'function requestSeek(percent) {' 'readonly property real playerProgressHeight:' 'pendingSeekDuration' 'Optimistic seek duration'
qsw_assert_section_contains "$PLAYER" 'function requestSeek(percent) {' 'readonly property real playerProgressHeight:' '"position"' 'Player backend position command'
qsw_assert_section_contains "$PLAYER" 'function requestSeek(percent) {' 'readonly property real playerProgressHeight:' 'root.pendingSeekPlayer' 'Optimistic seek backend identity'
qsw_assert_count "$DASHBOARD" 'root.seekDashboardMediaAtPointer(' 2 'Two progress bars use shared pointer seek helper'
for token in 'anchors.fill: parent' 'enabled: root.mediaSeekSupported' 'acceptedButtons: Qt.LeftButton' 'hoverEnabled: true' 'preventStealing: true' 'cursorShape: Qt.PointingHandCursor' '!root.layoutEditMode' '!root.cardEditMode' 'mouse.x' 'onPressed: function(mouse)' 'mouse.accepted = true'; do
    qsw_assert_section_contains "$DASHBOARD" 'id: compactMediaSeekMouseArea' 'id: wideMediaSeekMouseArea' "$token" "Compact seek hit area: $token"
    qsw_assert_section_contains "$DASHBOARD" 'id: wideMediaSeekMouseArea' 'Text {' "$token" "Wide seek hit area: $token"
done
height_count="$(grep -Ec 'Layout\.preferredHeight: 14' "$DASHBOARD")"
[[ "$height_count" -ge 4 ]] || { echo "Expected at least four progress hit-area height declarations, got $height_count" >&2; exit 1; }
qsw_assert_section_contains "$DASHBOARD" 'function seekDashboardMediaAtPointer(' '// The shared Player payload stores' '(x / width) * 100' 'Pointer seek maps local x to percent'
qsw_assert_section_contains "$DASHBOARD" 'function seekDashboardMediaAtPointer(' '// The shared Player payload stores' 'Math.max(0, Math.min(100' 'Pointer seek clamps percent'
qsw_assert_section_contains "$DASHBOARD" 'function seekDashboardMediaAtPointer(' '// The shared Player payload stores' 'width <= 0' 'Pointer seek guards zero width'
qsw_assert_section_contains "$DASHBOARD" 'function seekDashboardMediaAtPointer(' '// The shared Player payload stores' 'root.seekDashboardMediaToPercent(' 'Pointer seek delegates to shared helper'
qsw_assert_not_contains "$DASHBOARD" 'Quickshell.execDetached' 'Dashboard seek must not spawn a process'
qsw_assert_not_contains "$DASHBOARD" 'scripts/player' 'Dashboard seek must not duplicate backend route'
qsw_assert_contains "$SHELL_SCRIPT" 'source "$PLAYER_SCRIPT_DIR/player.d/controls.sh"' 'Shared player_pausing entry point'
qsw_assert_contains "$CONTROLS" 'position) position "$2" "$3" "$4" ;;' 'Shared seek command dispatch'
qsw_assert_contains "$CONTROLS" 'deadbeef_mpris_player="DeaDBeeF"' 'DeaDBeeF canonical MPRIS identity'
qsw_assert_contains "$CONTROLS" 'position "$deadbeef_target_seconds"' 'DeaDBeeF seeks in seconds'
qsw_assert_contains "$CONTROLS" '(p * d) / 100000' 'DeaDBeeF millisecond conversion'
qsw_assert_contains "$CONTROLS" 'mopidy_seek_percent "$pos_percent" "$duration_ms"' 'Mopidy seek reuses shared route'
qsw_assert_contains "$CONTROLS" 'set_property\", \"time-pos' 'MPV seek reuses property route'
qsw_assert_contains "$CONTROLS" 'playerctl -p "$player_name" position "$target_seconds"' 'MPRIS seek uses selected player'
qsw_assert_contains "$CONTROLS" 'length_us="$duration_ms"' 'MPRIS duration unit conversion'
qsw_assert_not_contains "$CONTROLS" 'done < <(playerctl -l 2>/dev/null' 'Seek route does not rediscover MPRIS players'
echo 'Dashboard Media click-to-seek: backend gating, proportional click mapping and shared Player seek route: OK'
echo 'Dashboard Media click-to-seek: OK'
