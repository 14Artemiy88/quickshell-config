#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
MAIN="$ROOT/components/mopidy/Mopidy.qml"
QUEUE="$ROOT/components/mopidy/MopidyTopPanel.qml"
TRACK="$ROOT/components/mopidy/MopidyQueueTrackRow.qml"
ALBUM="$ROOT/components/mopidy/MopidyAlbumHeader.qml"
CONFIG="$ROOT/Config.qml"
PLAYER="$ROOT/components/Player.qml"
fail() { echo "Mopidy remaining-time sign: FAIL: $*" >&2; exit 1; }

qsw_assert_contains "$MAIN" 'function trackShowsRemainingTime(track)' 'current-track remaining predicate'
qsw_assert_contains "$MAIN" 'function albumShowsRemainingTime(itemData)' 'current-album remaining predicate'
qsw_assert_contains "$MAIN" 'return remaining ? "-" + formatted : formatted' 'duration formatter marks remaining values'
qsw_assert_contains "$QUEUE" 'controller.formatDuration(controller.queueRemainingDuration, true)' 'queue remaining mode adds sign'
qsw_assert_contains "$TRACK" 'controller.formatDuration(controller.trackDisplayDuration(itemData.track), controller.trackShowsRemainingTime(itemData.track))' 'track remaining condition is displayed'
qsw_assert_contains "$ALBUM" 'controller.formatDuration(controller.albumDisplayDuration(itemData), controller.albumShowsRemainingTime(itemData))' 'album remaining condition is displayed'
qsw_assert_contains "$QUEUE" 'controller.formatDuration(controller.queueTotalDuration, false)' 'total queue duration remains unsigned'

# Mopidy keeps the 1s poll while playing and relaxes to 2s only when the
# reported state is paused/stopped. Unknown/offline state retains fast recovery.
qsw_assert_contains "$MAIN" 'property string mopidyPlaybackState: "unknown"' 'Mopidy starts with an unknown state'
qsw_assert_contains "$MAIN" '(root.mopidyPlaybackState === "paused" || root.mopidyPlaybackState === "stopped") ? 2000 : 1000' 'Mopidy only slows status polling while paused/stopped'
qsw_assert_contains "$MAIN" 'interval: root.effectiveStatusPollInterval' 'combined status/position timer uses the state-aware cadence'
qsw_assert_contains "$MAIN" 'root.refreshMopidyStatus()' 'status refresh remains available for user actions and resume'
qsw_assert_contains "$CONFIG" 'property int playerUpdateInterval: SettingsDefaults.value("playerUpdateInterval")' 'Player default refresh interval remains 1000ms'
qsw_assert_contains "$PLAYER" 'interval: root.effectivePlayerPollInterval' 'Player timer follows active/idle adaptive update interval'
qsw_assert_contains "$PLAYER" 'var configured = Number(Config.playerUpdateInterval || 1000)' 'active Player cadence remains configurable'

# The mpv backend marks only known remaining-time values; unknown/live streams
# keep an empty value.
qsw_assert_contains "$ROOT/scripts/player.d/backend_mpv.sh" 'timeleft="-$timeleft"' 'mpv remaining-time sign'
qsw_assert_contains "$ROOT/scripts/mopidy/player_backend.sh" 'time_left="-$time_left"' 'Mopidy Player countdown sign'
qsw_assert_contains "$ROOT/scripts/mopidy/player_backend.sh" '(( current_length > 0 ))' 'unknown-duration guard'
qsw_assert_contains "$ROOT/scripts/player.d/backend_mpv.sh" 'timeleft=""' 'unknown duration stays blank'

for file in "$QUEUE" "$TRACK" "$ALBUM"; do
  qsw_assert_delimiter_balance "$file" "${file##*/} delimiter balance"
done
printf 'Mopidy remaining-time sign: polling cadence and QML delimiters OK\n'
