#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
MOCK_DIR="$(mktemp -d)"
trap 'rm -rf "$MOCK_DIR"' EXIT
STATE_FILE="$MOCK_DIR/state"
POSITION_FILE="$MOCK_DIR/position"
CALLS_FILE="$MOCK_DIR/calls"
export QS_STATE_DIR="$MOCK_DIR/state-dir"
mkdir -p "$QS_STATE_DIR"
printf 'paused\n' > "$STATE_FILE"
printf '42000\n' > "$POSITION_FILE"

source "$ROOT/scripts/mopidy/player_backend.sh"

mopidy_rpc_batch() {
  local payload="$1" methods
  methods="$(jq -r '[.[] | .method] | join(",")' <<< "$payload")"
  printf 'BATCH %s\n' "$methods" >> "$CALLS_FILE"
  case "$methods" in
    core.playback.get_current_tl_track,core.playback.get_time_position)
      printf '[{"jsonrpc":"2.0","id":1,"result":{"tlid":9,"track":{"length":120000}}},{"jsonrpc":"2.0","id":2,"result":%s}]\n' "$(cat "$POSITION_FILE")"
      ;;
    core.playback.get_state,core.playback.get_time_position)
      printf '[{"jsonrpc":"2.0","id":1,"result":"%s"},{"jsonrpc":"2.0","id":2,"result":%s}]\n' "$(cat "$STATE_FILE")" "$(cat "$POSITION_FILE")"
      ;;
    *) echo "unexpected Mopidy batch: $methods" >&2; return 1 ;;
  esac
}

mopidy_rpc() {
  local method="$1" params="${2:-}"
  printf '%s %s\n' "$method" "$params" >> "$CALLS_FILE"
  case "$method" in
    core.playback.get_state)
      printf '{"result":"%s"}\n' "$(cat "$STATE_FILE")"
      ;;
    core.playback.resume)
      printf 'playing\n' > "$STATE_FILE"
      printf '42100\n' > "$POSITION_FILE"
      printf '{"result":null}\n'
      ;;
    core.playback.stop|core.playback.play|core.playback.seek)
      echo "unexpected forced recovery command: $method" >&2
      return 1
      ;;
    *) printf '{"result":null}\n' ;;
  esac
}

mopidy_pause_toggle
[[ "$(cat "$STATE_FILE")" == playing ]]
[[ "$(cat "$POSITION_FILE")" == 42100 ]]
[[ "$(grep -c '^BATCH core.playback.get_current_tl_track,core.playback.get_time_position$' "$CALLS_FILE")" == 1 ]]
[[ "$(grep -c '^BATCH core.playback.get_state,core.playback.get_time_position$' "$CALLS_FILE")" == 1 ]]
[[ "$(grep -c '^core.playback.resume ' "$CALLS_FILE")" == 1 ]]
! grep -Eq '^core\\.playback\\.(stop|play|seek) ' "$CALLS_FILE"
printf 'mopidy resume batch poll: OK (one coherent progress request, no forced restart)\n'
