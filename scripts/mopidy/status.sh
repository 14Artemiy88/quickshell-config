#!/bin/bash
set -euo pipefail

MOPIDY_RPC_URL="${MOPIDY_RPC_URL:-http://localhost:6680/mopidy/rpc}"
SCRIPT_PATH="${BASH_SOURCE[0]}"
SCRIPT_DIR="${SCRIPT_PATH%/*}"
[[ "$SCRIPT_DIR" != "$SCRIPT_PATH" ]] || SCRIPT_DIR=.
source "$SCRIPT_DIR/pulse_mixer.sh"

state_dir="${QS_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/quickshell-widgets}"
restore_volume=""
if [[ -r "$state_dir/mopidy-volume-restore" ]]; then
    IFS= read -r restore_volume < "$state_dir/mopidy-volume-restore" || true
fi
restore_volume_json=null
if [[ "$restore_volume" =~ ^[0-9]+$ ]] && (( restore_volume >= 1 && restore_volume <= 100 )); then
    restore_volume_json="$restore_volume"
fi

emit_offline() {
    printf '{"mixer":{"ok":false,"volume":null,"mute":null,"restore_volume":%s},"playback":{"ok":false,"random":false,"repeat":false,"single":false,"state":"unknown"},"position":{"ok":false,"current_tlid":null,"position_ms":0,"tracklist_version":null}}\n' "$restore_volume_json"
}

case "${1:-state}" in
    state) ;;
    *) echo "Usage: $0 state" >&2; exit 2 ;;
esac

# Poll mixer state, playback state/preferences, and the lightweight playback
# position snapshot in one JSON-RPC batch. These values are read-only and can
# share a request; actions still use their dedicated scripts so command
# semantics and acknowledgements stay unchanged.
response=$(curl -sS --connect-timeout 1 --max-time 3 \
    -H 'Content-Type: application/json' \
    -d '[
        {"jsonrpc":"2.0","id":1,"method":"core.mixer.get_volume"},
        {"jsonrpc":"2.0","id":2,"method":"core.mixer.get_mute"},
        {"jsonrpc":"2.0","id":3,"method":"core.tracklist.get_random"},
        {"jsonrpc":"2.0","id":4,"method":"core.tracklist.get_repeat"},
        {"jsonrpc":"2.0","id":5,"method":"core.tracklist.get_single"},
        {"jsonrpc":"2.0","id":6,"method":"core.tracklist.get_version"},
        {"jsonrpc":"2.0","id":7,"method":"core.playback.get_current_tl_track"},
        {"jsonrpc":"2.0","id":8,"method":"core.playback.get_time_position"},
        {"jsonrpc":"2.0","id":9,"method":"core.playback.get_state"}
    ]' \
    "$MOPIDY_RPC_URL" 2>/dev/null) || {
    emit_offline
    exit 0
}

pulse_mute="$(mopidy_pulse_get_mute 2>/dev/null || true)"
jq -c --argjson restore_volume "$restore_volume_json" --arg pulse_mute "$pulse_mute" '
    def result($batch; $id):
        ([$batch[]? | select(.id == $id)][0] // {}) as $reply
        | if $reply.error? != null then null
          elif ($reply | has("result")) then $reply.result
          else null end;
    def bool_result($batch; $id):
        result($batch; $id) as $value
        | if ($value | type) == "boolean" then $value else null end;
    def effective_mute($batch; $id):
        bool_result($batch; $id) as $native
        | if $native == true or $pulse_mute == "true" then true
          elif $pulse_mute == "false" then false
          else $native end;

    . as $batch
    | result($batch; 1) as $raw_volume
    | (if ($raw_volume | type) == "number" and $raw_volume >= 0 and $raw_volume <= 100 and ($raw_volume | floor) == $raw_volume then $raw_volume else null end) as $volume
    | effective_mute($batch; 2) as $mute
    | bool_result($batch; 3) as $random
    | bool_result($batch; 4) as $repeat
    | bool_result($batch; 5) as $single
    | result($batch; 6) as $raw_version
    | result($batch; 7) as $raw_current_track
    | result($batch; 8) as $raw_position
    | result($batch; 9) as $raw_playback_state
    | (if ($raw_position | type) == "number" and $raw_position >= 0 and ($raw_position | floor) == $raw_position then $raw_position else 0 end) as $position_ms
    | {
        mixer: {
            ok: ($volume != null or $mute != null),
            volume: $volume,
            mute: $mute,
            pulse_mute_available: ($pulse_mute == "true" or $pulse_mute == "false"),
            restore_volume: $restore_volume
        },
        playback: {
            ok: ($random != null and $repeat != null and $single != null),
            random: ($random // false),
            repeat: ($repeat // false),
            single: ($single // false),
            state: (
                if ($raw_playback_state | type) == "string" and
                   (["playing", "paused", "stopped"] | index($raw_playback_state | ascii_downcase)) != null
                then ($raw_playback_state | ascii_downcase)
                else "unknown" end
            )
        },
        position: {
            ok: (
                ((($raw_version | type) == "number" and $raw_version >= 0 and ($raw_version | floor) == $raw_version) or
                 (($raw_version | type) == "string" and ($raw_version | test("^[0-9]+$")))) and
                ([$batch[] | select(.id == 7)] | length) == 1 and
                ([$batch[] | select(.id == 8)] | length) == 1 and
                ([$batch[] | select((.id == 6 or .id == 7 or .id == 8) and .error? != null)] | length) == 0
            ),
            tracklist_version: (
                if ($raw_version | type) == "number" and $raw_version >= 0 and ($raw_version | floor) == $raw_version then $raw_version
                elif ($raw_version | type) == "string" and ($raw_version | test("^[0-9]+$")) then ($raw_version | tonumber)
                else null end
            ),
            current_tlid: (
                if ($raw_current_track | type) == "object" then
                    ($raw_current_track.tlid // null) as $tlid
                    | if ($tlid | type) == "number" and $tlid >= 0 and ($tlid | floor) == $tlid then $tlid
                      elif ($tlid | type) == "string" and ($tlid | test("^[0-9]+$")) then ($tlid | tonumber)
                      else null end
                else null end
            ),
            position_ms: $position_ms
        }
    }
' <<< "$response" 2>/dev/null || emit_offline
