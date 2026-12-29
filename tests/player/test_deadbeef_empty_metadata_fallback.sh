#!/bin/bash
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

# DeaDBeeF stays running. Its explicit isplaying/ispaused flags distinguish
# an idle open application from a current track with no descriptive/timing tags.
cat > "$TMP_DIR/bin/pgrep" <<'STUB'
#!/bin/bash
[[ "${1:-}" == "-x" && "${2:-}" == 'deadbeef(-main)?' ]]
STUB
cat > "$TMP_DIR/bin/deadbeef" <<'STUB'
#!/bin/bash
[[ "${1:-}" == "--nowplaying-tf" ]] || exit 1
if [[ "${DB_STOPPED:-0}" == "1" ]]; then
    printf 'nothing\n'
    exit 0
fi
printf '%s|%s||||||||\n' "${DB_PLAYING:-0}" "${DB_PAUSED:-0}"
STUB
# The player script deliberately falls back to playerctl's global MPRIS
# selection after probing the configured backends. Keep this unit test isolated
# from an unrelated live desktop player (for example a browser tab) so it only
# exercises the DeaDBeeF backend fixtures defined above.
cat > "$TMP_DIR/bin/playerctl" <<'STUB'
#!/bin/bash
exit 1
STUB
chmod +x "$TMP_DIR/bin/pgrep" "$TMP_DIR/bin/deadbeef" "$TMP_DIR/bin/playerctl"

for state in playing paused; do
    if [[ "$state" == "playing" ]]; then
        export DB_PLAYING=1 DB_PAUSED=0
        expected_icon=''
    else
        export DB_PLAYING=0 DB_PAUSED=1
        expected_icon=''
    fi
    export DB_STOPPED=0
    output="$("$ROOT/scripts/player" --priority deadbeef)"
    jq -e --arg icon "$expected_icon" \
      '.player == "deadbeef" and .text == "DeaDBeeF" and .status == $icon and .first_line == "" and .second_line == "" and .third_line == "" and .text != "silence"' \
      <<< "$output" >/dev/null || {
        printf 'Active DeaDBeeF with empty metadata was not labelled with the player name (%s). JSON: %s\n' "$state" "$output" >&2
        exit 1
      }
done

# A real stopped response must retain the ordinary Silence state, even though
# DeaDBeeF remains running and its process check succeeds.
export DB_PLAYING=0 DB_PAUSED=0
export DB_STOPPED=0
output="$("$ROOT/scripts/player" --priority deadbeef)"
jq -e '.player == "" and .text == "silence"' <<< "$output" >/dev/null || {
    printf 'Open but idle DeaDBeeF was incorrectly treated as an active track. JSON: %s\n' "$output" >&2
    exit 1
}

# DeaDBeeF's legacy stopped response must also remain Silence.
export DB_STOPPED=1
output="$("$ROOT/scripts/player" --priority deadbeef)"
jq -e '.player == "" and .text == "silence"' <<< "$output" >/dev/null || {
    printf 'Stopped DeaDBeeF was incorrectly retained as active. JSON: %s\n' "$output" >&2
    exit 1
}

printf 'DeaDBeeF Playing/Paused empty-metadata fallback and idle/stopped-state distinction: OK\n'
