#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
MOCK_DIR="$(mktemp -d)"
trap 'rm -rf "$MOCK_DIR"' EXIT
CALLS_FILE="$MOCK_DIR/calls"
export QS_STATE_DIR="$MOCK_DIR/state"
mkdir -p "$QS_STATE_DIR"

source "$ROOT/scripts/mopidy/player_backend.sh"

mopidy_rpc_batch() {
  local methods
  methods="$(jq -r '[.[] | .method] | join(",")' <<< "$1")"
  printf 'BATCH %s\n' "$methods" >> "$CALLS_FILE"
  case "$methods" in
    core.playback.get_current_tl_track,core.playback.get_time_position)
      printf '[{"jsonrpc":"2.0","id":1,"result":{"tlid":19,"track":{"length":60000}}},{"jsonrpc":"2.0","id":2,"result":12000}]\n'
      ;;
    *) echo "unexpected batch: $methods" >&2; return 1 ;;
  esac
}

mopidy_rpc() {
  local method="$1"
  printf '%s\n' "$method" >> "$CALLS_FILE"
  case "$method" in
    core.playback.get_state)
      printf '{"jsonrpc":"2.0","id":1,"result":"paused"}\n'
      ;;
    core.playback.resume)
      # Simulate curl timing out after the request body was sent.
      return 28
      ;;
    core.playback.stop|core.playback.play|core.playback.seek)
      echo "unexpected forced recovery after transport failure: $method" >&2
      return 99
      ;;
    *) return 1 ;;
  esac
}

if mopidy_pause_toggle; then
  echo 'resume transport failure unexpectedly reported success' >&2
  exit 1
fi
! grep -Eq '^core\.playback\.(stop|play|seek)$' "$CALLS_FILE"
grep -Fq 'core.playback.resume returned no valid RPC acknowledgement; skipping forced recovery' "$QS_STATE_DIR/mopidy-control.log"
printf 'mopidy resume transport failure: OK (no destructive forced restart)\n'
