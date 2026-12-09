#!/usr/bin/env bash
set -euo pipefail
# This test measures jq calls made by a nested application process. Bash
# automatically sources BASH_ENV for every non-interactive child shell; a
# developer/CI startup hook can therefore invoke the PATH-injected jq spy and
# be mistaken for application work. Keep the current test environment intact,
# but prevent that unrelated startup hook from contaminating child-process
# measurements.
unset BASH_ENV
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
mkdir -p "$TMP_DIR/bin" "$TMP_DIR/runtime" "$TMP_DIR/config/quickshell-widgets" "$TMP_DIR/data" "$TMP_DIR/state" "$TMP_DIR/cache" "$TMP_DIR/home"
# This test measures repeated metadata parsing, not the one-time legacy
# settings/calendar migration performed by scripts/env on first startup.
: > "$TMP_DIR/config/quickshell-widgets/.migration-settings-v1"
: > "$TMP_DIR/data/.migration-calendar-notes-v1"
REAL_JQ="$(command -v jq)"
export REAL_JQ JQ_CALL_LOG="$TMP_DIR/jq-calls"
export HOME="$TMP_DIR/home" XDG_RUNTIME_DIR="$TMP_DIR/runtime" XDG_CONFIG_HOME="$TMP_DIR/config"
export XDG_DATA_HOME="$TMP_DIR/data" XDG_STATE_HOME="$TMP_DIR/state" XDG_CACHE_HOME="$TMP_DIR/cache"
export QS_PROJECT_DIR="$ROOT" QS_CONFIG_DIR="$TMP_DIR/config/quickshell-widgets"
export QS_DATA_DIR="$TMP_DIR/data" QS_STATE_DIR="$TMP_DIR/state" QS_CACHE_DIR="$TMP_DIR/cache"
export MOPIDY_RPC_URL='http://mopidy.test/mopidy/rpc'
export PATH="$TMP_DIR/bin:$PATH"
fail() { echo "Mopidy player metadata batched parse: FAIL: $*" >&2; exit 1; }

cat > "$TMP_DIR/bin/jq" <<'STUB'
#!/usr/bin/env bash
printf 'jq\n' >> "$JQ_CALL_LOG"
exec "$REAL_JQ" "$@"
STUB
cat > "$TMP_DIR/bin/pgrep" <<'STUB'
#!/usr/bin/env bash
[[ "${1:-}" == '-x' && "${2:-}" == 'mopidy' ]]
STUB
cat > "$TMP_DIR/bin/curl" <<'STUB'
#!/usr/bin/env bash
[[ "${CURL_FAIL:-0}" == 1 ]] && exit 7
body=""
while (($#)); do
    case "$1" in
        -d) body="${2:-}"; shift 2 ;;
        *) shift ;;
    esac
done
if [[ "$body" == *"core.library.lookup"* ]]; then
    printf '%s' "${MOPIDY_LOOKUP_RESPONSE:-[]}"
else
    printf '%s' "${MOPIDY_RESPONSE:-}"
fi
STUB
chmod +x "$TMP_DIR/bin/jq" "$TMP_DIR/bin/pgrep" "$TMP_DIR/bin/curl"

export MOPIDY_RESPONSE='[
  {"jsonrpc":"2.0","id":3,"result":12345},
  {"jsonrpc":"2.0","id":2,"result":{"tlid":7,"track":{"name":"Song with \"quotes\" and\nnewline","artists":[{"name":"Artist\nA"}],"album":{"name":"Album\" title","date":"2024","uri":"local:album:1"},"length":240000,"uri":"http://music.test/track"}}},
  {"jsonrpc":"2.0","id":1,"result":"playing"}
]'

run_backend() {
  bash -c '
    source "$QS_PROJECT_DIR/scripts/player.d/common.sh"
    source "$QS_PROJECT_DIR/scripts/mopidy/player_backend.sh"
    mopidy_cover_for_track() { printf "%s\\n" "$DEFAULT_IMG"; }
    get_mopidy_player_metadata
  '
}

: > "$JQ_CALL_LOG"
output="$(run_backend)"
"$REAL_JQ" -e '
  .player == "mopidy" and .first_line == "Song with \"quotes\" and\nnewline" and
  .second_line == "2024 - Album\" title" and .text == "Artist\nA" and
  .position == "5" and .duration == "240000" and .timeleft == "-03:47"
' <<< "$output" >/dev/null || fail "metadata changed or multiline fields were damaged: $output"
[[ "$(wc -l < "$JQ_CALL_LOG")" -eq 1 ]] || fail "expected one metadata jq; Player JSON serialization should not launch jq (got $(wc -l < "$JQ_CALL_LOG"))"

# A paused response with shuffled result IDs must remain valid, and optional fields
# must retain the previous safe defaults.
export MOPIDY_RESPONSE='[
  {"jsonrpc":"2.0","id":2,"result":{"tlid":8,"track":{"name":"Paused track","artists":[],"album":{},"uri":"http://music.test/paused"}}},
  {"jsonrpc":"2.0","id":1,"result":"paused"},
  {"jsonrpc":"2.0","id":3,"result":null}
]'
export MOPIDY_LOOKUP_RESPONSE='[]'
: > "$JQ_CALL_LOG"
output="$(run_backend)"
"$REAL_JQ" -e '.player == "mopidy" and .first_line == "Paused track" and .text == "music" and .position == "" and .duration == "0" and .timeleft == ""' <<< "$output" >/dev/null || fail "paused/missing optional fields changed: $output"
[[ "$(wc -l < "$JQ_CALL_LOG")" -eq 3 ]] || fail "artistless track should parse its primary snapshot plus construct and parse the lazy lookup batch"

# Invalid/offline RPC payload must not fabricate a Mopidy player result.
export CURL_FAIL=1
: > "$JQ_CALL_LOG"
output="$(run_backend || true)"
[[ -z "$output" ]] || fail "offline Mopidy RPC unexpectedly produced metadata: $output"
# One jq parse attempt handles the empty response; no separate per-field parsing occurs.
[[ "$(wc -l < "$JQ_CALL_LOG")" -eq 1 ]] || fail "offline response ran jq more than once"

printf 'Mopidy player metadata batched parse: OK\n'
