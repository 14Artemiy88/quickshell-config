#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
mkdir -p "$TMP_DIR/bin" "$TMP_DIR/runtime" "$TMP_DIR/config" "$TMP_DIR/data" "$TMP_DIR/state" "$TMP_DIR/cache" "$TMP_DIR/home"
export PATH="$TMP_DIR/bin:$PATH"
export HOME="$TMP_DIR/home"
export XDG_RUNTIME_DIR="$TMP_DIR/runtime"
export XDG_CONFIG_HOME="$TMP_DIR/config"
export XDG_DATA_HOME="$TMP_DIR/data"
export XDG_STATE_HOME="$TMP_DIR/state"
export XDG_CACHE_HOME="$TMP_DIR/cache"
export PLAYERCTL_CALL_LOG="$TMP_DIR/playerctl.log"

cat > "$TMP_DIR/bin/playerctl" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$PLAYERCTL_CALL_LOG"
if [[ "${1:-}" == "-l" ]]; then
    printf '%s\n' "${PLAYERCTL_PLAYERS:-spotify}"
    exit 0
fi
if [[ "${1:-}" == "-p" && "${2:-}" == "spotify" && "${3:-}" == "metadata" && "${4:-}" == "-f" ]]; then
    printf '%s\n' "${PLAYERCTL_SPOTIFY_METADATA:-}"
    exit 0
fi
if [[ "${1:-}" == "metadata" && "${2:-}" == "-f" ]]; then
    printf '%s\n' "${PLAYERCTL_DEFAULT_METADATA:-}"
    exit 0
fi
if [[ "${1:-}" == "metadata" && "${2:-}" == "mpris:length" ]]; then
    printf '60000000\n'
    exit 0
fi
if [[ "${1:-}" == "position" ]]; then
    if [[ -z "${2:-}" ]]; then printf '12.0\n'; fi
    exit 0
fi
case "${1:-}" in
    play-pause|next|previous) exit 0 ;;
esac
exit 1
STUB
cat > "$TMP_DIR/bin/pgrep" <<'STUB'
#!/usr/bin/env bash
[[ "${1:-}" == "-x" && "${2:-}" == "mpv" && "${MPV_RUNNING:-0}" == "1" ]]
STUB
cat > "$TMP_DIR/bin/socat" <<'STUB'
#!/usr/bin/env bash
printf '%s' "${MPV_RESPONSE:-}"
STUB
chmod +x "$TMP_DIR/bin/playerctl" "$TMP_DIR/bin/pgrep" "$TMP_DIR/bin/socat"

# A configured player is paused, while the playerctl default MPRIS source is
# actively playing in an application which is not in the Player priority list.
export PLAYERCTL_PLAYERS=$'spotify\nfirefox.instance_123'
export PLAYERCTL_SPOTIFY_METADATA=$'Paused\x1fPaused Spotify Track\x1fSpotify Artist\x1f1000000\x1f60000000\x1f\x1f\x1fhttps://open.spotify.com/track/paused'
export PLAYERCTL_DEFAULT_METADATA=$'Playing\x1fFirefox Audio\x1fFirefox Artist\x1f2000000\x1f60000000\x1f\x1f\x1fhttps://example.test/audio'
: > "$PLAYERCTL_CALL_LOG"
output="$("$ROOT/scripts/player" --priority spotify)"
jq -e '.player == "playerctl" and .first_line == "Firefox Audio" and .second_line == "Firefox Artist" and .status != ""' <<< "$output" >/dev/null || {
    printf 'The default active playerctl source did not replace a paused configured player: %s\n' "$output" >&2
    exit 1
}
grep -Eq '^metadata -f ' "$PLAYERCTL_CALL_LOG" || {
    echo 'Fallback did not query playerctl without an explicit -p backend' >&2
    cat "$PLAYERCTL_CALL_LOG" >&2
    exit 1
}

# mpv is also inspected for its actual pause state. A paused mpv process must
# not suppress the currently playing playerctl default source.
export MPV_RUNNING=1
export MPV_RESPONSE=$'{"request_id":1,"data":"Paused mpv track"}\n{"request_id":2,"data":4}\n{"request_id":3,"data":60}\n{"request_id":4,"data":null}\n{"request_id":5,"data":true}\n'
: > "$PLAYERCTL_CALL_LOG"
output="$("$ROOT/scripts/player" --priority mpv)"
jq -e '.player == "playerctl" and .first_line == "Firefox Audio" and .status != ""' <<< "$output" >/dev/null || {
    printf 'Paused mpv source blocked the active playerctl fallback: %s\n' "$output" >&2
    exit 1
}
unset MPV_RUNNING MPV_RESPONSE

# A configured Playing backend retains priority and prevents an unnecessary
# global playerctl fallback.
export PLAYERCTL_SPOTIFY_METADATA=$'Playing\x1fSpotify Playing\x1fSpotify Artist\x1f1000000\x1f60000000\x1f\x1f\x1fhttps://open.spotify.com/track/playing'
: > "$PLAYERCTL_CALL_LOG"
output="$("$ROOT/scripts/player" --priority spotify)"
jq -e '.player == "spotify" and .first_line == "Spotify Playing"' <<< "$output" >/dev/null || {
    printf 'Configured Playing source lost its priority: %s\n' "$output" >&2
    exit 1
}
if grep -Eq '^metadata -f ' "$PLAYERCTL_CALL_LOG"; then
    echo 'Global playerctl fallback ran even though a configured source is Playing' >&2
    cat "$PLAYERCTL_CALL_LOG" >&2
    exit 1
fi

# If playerctl has no usable source, the first configured Paused payload remains
# available instead of incorrectly displaying the global Silence state.
export PLAYERCTL_DEFAULT_METADATA=$'Stopped\x1f\x1f\x1f\x1f\x1f\x1f\x1f'
export PLAYERCTL_SPOTIFY_METADATA=$'Paused\x1fPaused Spotify Track\x1fSpotify Artist\x1f1000000\x1f60000000\x1f\x1f\x1fhttps://open.spotify.com/track/paused'
output="$("$ROOT/scripts/player" --priority spotify)"
jq -e '.player == "spotify" and .first_line == "Paused Spotify Track" and .status != ""' <<< "$output" >/dev/null || {
    printf 'Paused configured source was not preserved when playerctl had no active source: %s\n' "$output" >&2
    exit 1
}

# The synthetic default-player backend remains controllable through playerctl.
: > "$PLAYERCTL_CALL_LOG"
"$ROOT/scripts/player_pausing" pause playerctl
"$ROOT/scripts/player_pausing" next playerctl
"$ROOT/scripts/player_pausing" prev playerctl
"$ROOT/scripts/player_pausing" position 50 playerctl 60000000
for expected in 'play-pause' 'next' 'previous' 'metadata mpris:length' 'position 30.000000'; do
    grep -Fxq "$expected" "$PLAYERCTL_CALL_LOG" || {
        printf 'Default playerctl control command missing: %s\n' "$expected" >&2
        cat "$PLAYERCTL_CALL_LOG" >&2
        exit 1
    }
done

qsw_assert_contains "$ROOT/components/Player.qml" '"playerctl"].indexOf(String(root.player.player' 'Player exposes the Next control for the default playerctl source'
printf 'Player fallback to playerctl default source and transport routing: OK\n'
