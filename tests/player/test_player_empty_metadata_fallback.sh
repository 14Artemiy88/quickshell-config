#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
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

cat > "$TMP_DIR/bin/playerctl" <<'STUB'
#!/bin/bash
if [[ "${1:-}" == "-l" ]]; then
    printf '%s\n' "${MPRIS_PLAYERS:-spotify}"
    exit 0
fi
if [[ "${1:-}" == "-p" && "${3:-}" == "metadata" && "${4:-}" == "-f" ]]; then
    case "$2" in
        spotify) printf '%s\n' "${MPRIS_SPOTIFY:-}" ;;
        plasma-browser-integration) printf '%s\n' "${MPRIS_BROWSER:-}" ;;
        *) exit 1 ;;
    esac
    exit 0
fi
exit 1
STUB
chmod +x "$TMP_DIR/bin/playerctl"

# Active playback with an empty title must remain distinguishable from the
# global Silence state and retain the source's play/pause status.
export MPRIS_PLAYERS=spotify
export MPRIS_SPOTIFY=$'Playing\x1f   \x1fUnknown Artist\x1f1000000\x1f60000000\x1f00:59\x1f\x1fhttps://open.spotify.com/track/unknown'
output="$("$ROOT/scripts/player" --priority spotify)"
jq -e '.player == "spotify" and .text == "Spotify" and .first_line == "" and .status != "" and .text != "silence"' <<< "$output" >/dev/null || {
    printf 'Active MPRIS source with empty title was shown as Silence. JSON: %s\n' "$output" >&2
    exit 1
}

# Paused playback is also an active source for presentation purposes.
export MPRIS_SPOTIFY=$'Paused\x1f\x1fUnknown Artist\x1f1000000\x1f60000000\x1f00:59\x1f\x1fhttps://open.spotify.com/track/unknown'
output="$("$ROOT/scripts/player" --priority spotify)"
jq -e '.player == "spotify" and .text == "Spotify" and .status != ""' <<< "$output" >/dev/null || {
    printf 'Paused MPRIS source with empty title was not retained. JSON: %s\n' "$output" >&2
    exit 1
}

# A stopped service with an empty title is not active playback and must keep
# the ordinary Silence presentation.
export MPRIS_SPOTIFY=$'Stopped\x1f\x1fUnknown Artist\x1f1000000\x1f60000000\x1f00:59\x1f\x1fhttps://open.spotify.com/track/unknown'
output="$("$ROOT/scripts/player" --priority spotify)"
jq -e '.player == "" and .text == "silence"' <<< "$output" >/dev/null || {
    printf 'Stopped MPRIS source was incorrectly retained as active playback. JSON: %s\n' "$output" >&2
    exit 1
}

# A later backend with complete metadata must still win over an earlier
# incomplete source; the remembered placeholder is only a final fallback.
export MPRIS_PLAYERS=$'spotify\nplasma-browser-integration'
export MPRIS_SPOTIFY=$'Playing\x1f\x1fUnknown Artist\x1f1000000\x1f60000000\x1f00:59\x1f\x1fhttps://open.spotify.com/track/unknown'
export MPRIS_BROWSER=$'Playing\x1fBrowser Track\x1fBrowser Artist\x1f2000000\x1f60000000\x1f00:58\x1f\x1fhttps://www.youtube.com/watch?v=browser'
output="$("$ROOT/scripts/player" --priority spotify plasma-browser-integration)"
jq -e '.player == "plasma-browser-integration" and .first_line == "Browser Track" and .text == "Browser Artist"' <<< "$output" >/dev/null || {
    printf 'Empty-title fallback blocked a later valid backend. JSON: %s\n' "$output" >&2
    exit 1
}

# Dashboard all-source discovery must not turn incomplete sources into fake
# media entries; the placeholder is only for the normal single Player result.
output="$("$ROOT/scripts/player" --all --priority spotify)"
[[ "$output" == '[]' ]] || {
    printf 'All-source discovery emitted an incomplete track placeholder: %s\n' "$output" >&2
    exit 1
}

printf 'Player active-source fallback for empty track metadata: OK\n'
