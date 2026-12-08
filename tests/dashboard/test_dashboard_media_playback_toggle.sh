#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
DASHBOARD="$ROOT/components/Dashboard.qml"
PLAYER="$ROOT/components/Player.qml"
CONTROL="$ROOT/scripts/player.d/controls.sh"
WRAPPER="$ROOT/scripts/player_pausing"
CONFIG="$ROOT/Config.qml"

qsw_assert_section_contains "$DASHBOARD" 'readonly property string mediaPlaybackState: {' 'readonly property bool mediaPlaybackControlSupported:' 'if (status === "\uF04C") return "playing"' 'playing state maps from backend status'
qsw_assert_section_contains "$DASHBOARD" 'readonly property string mediaPlaybackState: {' 'readonly property bool mediaPlaybackControlSupported:' 'if (status === "\uF04B") return "paused"' 'paused state maps from backend status'
qsw_assert_section_contains "$DASHBOARD" 'readonly property string mediaPlaybackState: {' 'readonly property bool mediaPlaybackControlSupported:' 'return "unknown"' 'unknown playback state remains explicit'

for backend in deadbeef mopidy mpv org.telegram.desktop plasma-browser-integration spotify; do
    qsw_assert_section_contains "$DASHBOARD" 'readonly property bool mediaPlaybackControlSupported:' 'readonly property string mediaPlaybackActionIcon:' "\"$backend\"" "Dashboard pause support for $backend"
done
qsw_assert_section_contains "$DASHBOARD" 'readonly property bool mediaPlaybackControlSupported:' 'readonly property string mediaPlaybackActionIcon:' 'Settings.player' 'playback availability follows Player module setting'

qsw_assert_section_contains "$DASHBOARD" 'function toggleDashboardMediaPlayback() {' '// The shared Player payload stores' '!root.mediaPlaybackControlSupported' 'Dashboard playback action checks support'
qsw_assert_section_contains "$DASHBOARD" 'function toggleDashboardMediaPlayback() {' '// The shared Player payload stores' 'backend === ""' 'Dashboard playback action rejects missing backend'
qsw_assert_section_contains "$DASHBOARD" 'function toggleDashboardMediaPlayback() {' '// The shared Player payload stores' 'typeof root.playerSource.togglePlayback !== "function"' 'Dashboard playback action checks shared API'
qsw_assert_section_contains "$DASHBOARD" 'function toggleDashboardMediaPlayback() {' '// The shared Player payload stores' 'root.playerSource.togglePlayback()' 'Dashboard delegates to shared Player toggle'
qsw_assert_section_contains "$PLAYER" 'function togglePlayback() {' '    Process {' 'root.player.player' 'Player toggle uses selected backend'
qsw_assert_section_contains "$PLAYER" 'function togglePlayback() {' '    Process {' 'Quickshell.execDetached([' 'Player uses existing detached command route'
qsw_assert_section_contains "$PLAYER" 'function togglePlayback() {' '    Process {' 'Quickshell.shellDir + "/scripts/player_pausing"' 'Player uses public pause script'
qsw_assert_section_contains "$PLAYER" 'function togglePlayback() {' '    Process {' '"pause"' 'Player sends explicit pause operation'
qsw_assert_contains "$PLAYER" 'root.togglePlayback()' 'Player surface uses shared toggle'
qsw_assert_not_contains "$DASHBOARD" 'Quickshell.execDetached' 'Dashboard must not add its own process'
qsw_assert_not_contains "$DASHBOARD" 'scripts/player' 'Dashboard must not create a separate player command path'
qsw_assert_contains "$WRAPPER" 'source "$PLAYER_SCRIPT_DIR/player.d/controls.sh"' 'public pause wrapper routes to shared controls'
qsw_assert_contains "$CONTROL" 'pause) pause "$2" ;;' 'shared player control supports pause'
for backend in spotify plasma-browser-integration org.telegram.desktop; do
    qsw_assert_contains "$CONTROL" "[\"$backend\"]" "shared pause controller retains $backend"
done
qsw_assert_contains "$CONTROL" "['deadbeef']=" 'DeaDBeeF keeps its legacy pause mapping'
qsw_assert_contains "$CONTROL" 'deadbeef --toggle-pause' 'DeaDBeeF command remains explicit'
qsw_assert_contains "$CONTROL" 'mopidy_pause_toggle' 'Mopidy specialized pause remains available'
qsw_assert_contains "$CONTROL" 'MPV_SOCKET' 'MPV specialized pause remains available'

qsw_assert_section_contains "$DASHBOARD" 'id: mediaPlaybackButton' 'RowLayout {' 'infoCard.cardId === "media"' 'playback button appears only on Media card'
qsw_assert_section_contains "$DASHBOARD" 'id: mediaPlaybackButton' 'RowLayout {' 'root.mediaPlaybackControlSupported' 'playback button follows supported backend'
qsw_assert_section_contains "$DASHBOARD" 'id: mediaPlaybackButton' 'RowLayout {' '!root.cardEditMode' 'playback button hides during card editing'
qsw_assert_section_contains "$DASHBOARD" 'id: mediaPlaybackButton' 'RowLayout {' 'Accessible.role: Accessible.Button' 'playback button exposes button role'
qsw_assert_section_contains "$DASHBOARD" 'id: mediaPlaybackButton' 'RowLayout {' 'Accessible.name: root.mediaPlaybackActionName' 'playback button has state-aware accessible name'
qsw_assert_section_contains "$DASHBOARD" 'id: mediaPlaybackButton' 'RowLayout {' 'toolTipText: root.mediaPlaybackActionName' 'playback button tooltip follows action name'
qsw_assert_section_contains "$DASHBOARD" 'id: mediaPlaybackButton' 'RowLayout {' 'root.registerNavigationTarget(mediaPlaybackButton)' 'playback button registers keyboard target'
qsw_assert_section_contains "$DASHBOARD" 'id: mediaPlaybackButton' 'RowLayout {' 'root.unregisterNavigationTarget(mediaPlaybackButton)' 'playback button unregisters keyboard target'
qsw_assert_section_contains "$DASHBOARD" 'id: mediaPlaybackButton' 'RowLayout {' 'root.invalidateNavigationTarget(mediaPlaybackButton)' 'playback button invalidates keyboard target'
qsw_assert_section_contains "$DASHBOARD" 'id: mediaPlaybackButton' 'RowLayout {' 'Qt.Key_Return' 'playback button supports Return'
qsw_assert_section_contains "$DASHBOARD" 'id: mediaPlaybackButton' 'RowLayout {' 'Qt.Key_Enter' 'playback button supports Enter'
qsw_assert_section_contains "$DASHBOARD" 'id: mediaPlaybackButton' 'RowLayout {' 'Qt.Key_Space' 'playback button supports Space'
qsw_assert_section_contains "$DASHBOARD" 'id: mediaPlaybackButton' 'RowLayout {' 'root.toggleDashboardMediaPlayback()' 'pointer and keyboard activation share playback handler'
qsw_assert_section_not_contains "$DASHBOARD" 'id: mediaPlaybackButton' 'RowLayout {' 'forceActiveFocus()' 'playback hover must not pin active focus'
qsw_assert_section_contains "$DASHBOARD" 'id: mediaPlaybackButton' 'RowLayout {' 'Layout.preferredWidth: 28' 'playback control keeps compact width'
qsw_assert_section_contains "$DASHBOARD" 'id: mediaPlaybackButton' 'RowLayout {' 'Layout.preferredHeight: 28' 'playback control keeps compact height'
qsw_assert_section_contains "$DASHBOARD" 'id: mediaPlaybackButton' 'RowLayout {' 'borderWidth: 0' 'playback icon has no visible frame'
qsw_assert_section_contains "$DASHBOARD" 'id: mediaPlaybackButton' 'RowLayout {' 'hoverBorderEnabled: false' 'playback icon disables hover border'
qsw_assert_section_not_contains "$DASHBOARD" 'id: mediaPlaybackButton' 'RowLayout {' 'hoverBorderWidth:' 'playback icon does not define a hover border width'
qsw_assert_contains "$DASHBOARD" 'readonly property string mediaPlaybackActionIcon: root.mediaPlaybackState === "playing"' 'playback icon follows current state'
qsw_assert_contains "$DASHBOARD" '? Config.playerPlayingIcon : Config.playerPausedIcon' 'playback icon uses Player glyphs'
qsw_assert_contains "$CONFIG" 'property string playerPlayingIcon: SettingsDefaults.value("playerPlayingIcon")' 'playing icon keeps established glyph'
qsw_assert_contains "$CONFIG" 'property string playerPausedIcon: SettingsDefaults.value("playerPausedIcon")' 'paused icon keeps established glyph'

echo 'Dashboard Media Play/Pause: supported backends, shared command route, mouse/keyboard access and state-aware visuals: OK'
