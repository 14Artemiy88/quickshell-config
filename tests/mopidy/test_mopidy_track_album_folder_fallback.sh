#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
mkdir -p "$TMP_DIR/bin" "$TMP_DIR/runtime" "$TMP_DIR/config/quickshell-widgets" "$TMP_DIR/data" "$TMP_DIR/state" "$TMP_DIR/cache" "$TMP_DIR/home"
: > "$TMP_DIR/config/quickshell-widgets/.migration-settings-v1"
: > "$TMP_DIR/data/.migration-calendar-notes-v1"
REAL_JQ="$(command -v jq)"
export REAL_JQ HOME="$TMP_DIR/home" XDG_RUNTIME_DIR="$TMP_DIR/runtime" XDG_CONFIG_HOME="$TMP_DIR/config"
export XDG_DATA_HOME="$TMP_DIR/data" XDG_STATE_HOME="$TMP_DIR/state" XDG_CACHE_HOME="$TMP_DIR/cache"
export QS_PROJECT_DIR="$ROOT" QS_CONFIG_DIR="$TMP_DIR/config/quickshell-widgets"
export QS_DATA_DIR="$TMP_DIR/data" QS_STATE_DIR="$TMP_DIR/state" QS_CACHE_DIR="$TMP_DIR/cache"
export MOPIDY_RPC_URL='http://mopidy.test/mopidy/rpc' PATH="$TMP_DIR/bin:$PATH"
fail() { printf 'Mopidy track album folder fallback: FAIL: %s\n' "$1" >&2; exit 1; }

cat > "$TMP_DIR/bin/pgrep" <<'STUB'
#!/usr/bin/env bash
[[ "${1:-}" == '-x' && "${2:-}" == 'mopidy' ]]
STUB
cat > "$TMP_DIR/bin/curl" <<'STUB'
#!/usr/bin/env bash
body=""
while (($#)); do
    case "$1" in
        -d) body="${2:-}"; shift 2 ;;
        *) shift ;;
    esac
done
if [[ "$body" == *"core.library.lookup"* ]]; then
    printf '%s' '[]'
else
    printf '%s' "${MOPIDY_RESPONSE:-}"
fi
STUB
chmod +x "$TMP_DIR/bin/pgrep" "$TMP_DIR/bin/curl"

# Folder names are derived only from local paths; percent escapes are decoded
# before taking the parent directory's final component.
source "$ROOT/scripts/player.d/common.sh"
source "$ROOT/scripts/mopidy/player_backend.sh"
[[ "$(mopidy_track_folder_name 'file:///music/Artist%20Name/Album%20One/song.flac')" == 'Album One' ]] || fail 'percent-encoded local folder was not decoded'
[[ "$(mopidy_track_folder_name 'file://localhost/music/Artist/Album/song.flac')" == 'Album' ]] || fail 'localhost file URI folder was not resolved'
[[ -z "$(mopidy_track_folder_name 'file://remote-host/music/Album/song.flac')" ]] || fail 'remote file authority was treated as a local folder'
[[ -z "$(mopidy_track_folder_name 'https://music.example/Album/song.flac')" ]] || fail 'remote URL was treated as a local folder'
[[ -z "$(mopidy_track_folder_name 'file:///song.flac')" ]] || fail 'root-level track fabricated a folder name'

# The current Player metadata uses the folder only when album.name is absent.
export MOPIDY_RESPONSE='[
  {"jsonrpc":"2.0","id":1,"result":"playing"},
  {"jsonrpc":"2.0","id":2,"result":{"tlid":7,"track":{"name":"Song title","artists":[{"name":"Artist"}],"album":{"date":"2024"},"length":180000,"uri":"file:///music/Album%20One/song.flac"}}},
  {"jsonrpc":"2.0","id":3,"result":12000}
]'
mopidy_cover_for_track() { printf '%s\n' "$DEFAULT_IMG"; }
output="$(get_mopidy_player_metadata)"
"$REAL_JQ" -e '.player == "mopidy" and .first_line == "Song title" and .second_line == "2024 - Album One"' <<< "$output" >/dev/null || fail "Player did not use the parent folder as missing album fallback: $output"

export MOPIDY_RESPONSE='[
  {"jsonrpc":"2.0","id":1,"result":"playing"},
  {"jsonrpc":"2.0","id":2,"result":{"track":{"name":"Tagged song","artists":[{"name":"Artist"}],"album":{"name":"Real album"},"length":180000,"uri":"file:///music/Folder/song.flac"}}},
  {"jsonrpc":"2.0","id":3,"result":0}
]'
output="$(get_mopidy_player_metadata)"
"$REAL_JQ" -e '.second_line == "Real album"' <<< "$output" >/dev/null || fail 'real album metadata was replaced by folder name'

printf 'Mopidy track album folder fallback: OK\n'
