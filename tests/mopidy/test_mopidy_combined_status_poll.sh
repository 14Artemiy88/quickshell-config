#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
mkdir -p "$TMP_DIR/bin"
REAL_JQ="$(command -v jq)"
export REAL_JQ CURL_LOG="$TMP_DIR/curl-calls" JQ_CALL_LOG="$TMP_DIR/jq-calls"
export PATH="$TMP_DIR/bin:$PATH"
fail() { echo "Mopidy combined status polling: FAIL: $*" >&2; exit 1; }

cat > "$TMP_DIR/bin/curl" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
printf 'curl\n' >> "$CURL_LOG"
data=''
while (($#)); do
    case "$1" in
        -d) data="${2:-}"; shift 2 ;;
        *) shift ;;
    esac
done
if [[ "$data" == *'"id":9'* && "$data" == *'core.playback.get_state'* &&
      "$data" == *'core.mixer.get_volume'* &&
      "$data" == *'core.mixer.get_mute'* && "$data" == *'core.tracklist.get_random'* &&
      "$data" == *'core.tracklist.get_repeat'* && "$data" == *'core.tracklist.get_single'* &&
      "$data" == *'core.tracklist.get_version'* && "$data" == *'core.playback.get_current_tl_track'* &&
      "$data" == *'core.playback.get_time_position'* ]]; then
    cat <<'JSON'
[
 {"jsonrpc":"2.0","id":1,"result":63},
 {"jsonrpc":"2.0","id":2,"result":false},
 {"jsonrpc":"2.0","id":3,"result":true},
 {"jsonrpc":"2.0","id":4,"result":false},
 {"jsonrpc":"2.0","id":5,"result":true},
 {"jsonrpc":"2.0","id":6,"result":42},
 {"jsonrpc":"2.0","id":7,"result":{"tlid":9}},
 {"jsonrpc":"2.0","id":8,"result":123000},
 {"jsonrpc":"2.0","id":9,"result":"playing"}
]
JSON
elif [[ "$data" == *'core.mixer.get_volume'* ]]; then
    printf '{"jsonrpc":"2.0","id":1,"result":63}\n'
elif [[ "$data" == *'core.mixer.get_mute'* ]]; then
    printf '{"jsonrpc":"2.0","id":1,"result":false}\n'
elif [[ "$data" == *'core.tracklist.get_random'* ]]; then
    printf '{"jsonrpc":"2.0","id":1,"result":true}\n'
elif [[ "$data" == *'core.tracklist.get_repeat'* ]]; then
    printf '{"jsonrpc":"2.0","id":1,"result":false}\n'
elif [[ "$data" == *'core.tracklist.get_single'* ]]; then
    printf '{"jsonrpc":"2.0","id":1,"result":true}\n'
else
    printf '{}\n'
fi
STUB
cat > "$TMP_DIR/bin/jq" <<'STUB'
#!/usr/bin/env bash
printf 'jq\n' >> "$JQ_CALL_LOG"
exec "$REAL_JQ" "$@"
STUB
chmod +x "$TMP_DIR/bin/curl" "$TMP_DIR/bin/jq"

output="$("$ROOT/scripts/mopidy/status.sh" state)"
"$REAL_JQ" -e '
  .mixer.ok == true and .mixer.volume == 63 and .mixer.mute == false and
  .playback.ok == true and .playback.random == true and
  .playback.repeat == false and .playback.single == true and .playback.state == "playing" and
  .position.ok == true and .position.tracklist_version == 42 and
  .position.current_tlid == 9 and .position.position_ms == 123000
' <<< "$output" >/dev/null || fail "batched response was not normalized correctly: $output"
[[ "$(wc -l < "$CURL_LOG")" -eq 1 ]] || fail "expected one curl call, got $(wc -l < "$CURL_LOG")"
[[ "$(wc -l < "$JQ_CALL_LOG")" -eq 1 ]] || fail "expected one jq call, got $(wc -l < "$JQ_CALL_LOG")"

# A volume of zero and false boolean values must survive JSON normalization.
cat > "$TMP_DIR/bin/curl" <<'STUB'
#!/usr/bin/env bash
cat <<'JSON'
[
 {"id":1,"result":0}, {"id":2,"result":false},
 {"id":3,"result":false}, {"id":4,"result":false}, {"id":5,"result":false},
 {"id":6,"result":43}, {"id":7,"result":{"tlid":10}}, {"id":8,"result":0}, {"id":9,"result":"stopped"}
]
JSON
STUB
chmod +x "$TMP_DIR/bin/curl"
output="$("$ROOT/scripts/mopidy/status.sh" state)"
"$REAL_JQ" -e '.mixer.ok == true and .mixer.volume == 0 and .mixer.mute == false and .playback.ok == true and .playback.random == false and .playback.repeat == false and .playback.single == false and .playback.state == "stopped" and .position.ok == true and .position.current_tlid == 10 and .position.position_ms == 0' <<< "$output" >/dev/null || fail "zero/false values were lost: $output"

# If the backend does not return its playback state, status remains usable
# but the QML cadence falls back to the fast 1s recovery interval.
cat > "$TMP_DIR/bin/curl" <<'STUB'
#!/usr/bin/env bash
cat <<'JSON'
[
 {"id":1,"result":58}, {"id":2,"result":false},
 {"id":3,"result":true}, {"id":4,"result":false}, {"id":5,"result":false},
 {"id":6,"result":44}, {"id":7,"result":{"tlid":12}}, {"id":8,"result":27000}
]
JSON
STUB
chmod +x "$TMP_DIR/bin/curl"
output="$("$ROOT/scripts/mopidy/status.sh" state)"
"$REAL_JQ" -e '.mixer.ok == true and .playback.ok == true and .playback.state == "unknown" and .position.ok == true' <<< "$output" >/dev/null \
    || fail "missing playback state should preserve usable status and report unknown: $output"

# A partial batch keeps mixer and playback preferences usable even if the
# position subset fails independently; the UI retains its previous position.
cat > "$TMP_DIR/bin/curl" <<'STUB'
#!/usr/bin/env bash
cat <<'JSON'
[
 {"id":1,"result":55}, {"id":2,"result":false},
 {"id":3,"result":true}, {"id":4,"result":false}, {"id":5,"result":false},
 {"id":6,"error":{"message":"tracklist version unavailable"}},
 {"id":7,"result":{"tlid":11}}, {"id":8,"result":25000}, {"id":9,"result":"paused"}
]
JSON
STUB
chmod +x "$TMP_DIR/bin/curl"
output="$("$ROOT/scripts/mopidy/status.sh" state)"
"$REAL_JQ" -e '.mixer.ok == true and .playback.ok == true and .playback.state == "paused" and .position.ok == false' <<< "$output" >/dev/null \
    || fail "position RPC failure incorrectly invalidated unrelated status: $output"

# Offline RPC should produce valid JSON and mark both groups unavailable.
cat > "$TMP_DIR/bin/curl" <<'STUB'
#!/usr/bin/env bash
exit 7
STUB
chmod +x "$TMP_DIR/bin/curl"
output="$("$ROOT/scripts/mopidy/status.sh" state)"
"$REAL_JQ" -e '.mixer.ok == false and .mixer.volume == null and .playback.ok == false and .playback.state == "unknown" and .position.ok == false' <<< "$output" >/dev/null || fail "offline fallback is invalid: $output"
cat > "$TMP_DIR/bin/curl" <<'STUB'
#!/usr/bin/env bash
printf 'not-json\n'
STUB
chmod +x "$TMP_DIR/bin/curl"
output="$("$ROOT/scripts/mopidy/status.sh" state 2>/dev/null)"
"$REAL_JQ" -e '.mixer.ok == false and .playback.ok == false and .playback.state == "unknown" and .position.ok == false' <<< "$output" >/dev/null || fail "malformed RPC fallback is invalid: $output"
if "$ROOT/scripts/mopidy/status.sh" invalid >/dev/null 2>&1; then
    fail "unsupported mode was accepted"
fi

qml="$ROOT/components/mopidy/Mopidy.qml"
[[ "$(grep -c 'id: mopidyStatusProcess' "$qml")" -eq 1 ]] || fail "combined status process missing or duplicated"
if grep -qE 'id: (mixerProcess|playbackPrefsProcess)([^A-Za-z]|$)' "$qml"; then
    fail "separate mixer/playback preference poller remains"
fi
[[ "$(grep -c 'root.refreshMopidyStatus()' "$qml")" -ge 1 ]] || fail "combined polling timer does not refresh the shared status process"
grep -Fq 'scripts/mopidy/status.sh' "$qml" || fail "QML does not invoke the combined status script"
if grep -qE 'id: queuePositionProcess|refreshPlaybackPosition\(' "$qml"; then
    fail "separate playback-position poller remains"
fi
grep -Fq 'root.applyPlaybackPositionSnapshot(position)' "$qml" || fail "batched position snapshot is not applied"
grep -Fq '!root.queueMovePending && !root.queueReorderDragging' "$qml" || fail "position snapshot can race queue mutations"
grep -Fq 'property string mopidyPlaybackState: "unknown"' "$qml" || fail "Mopidy playback state is not tracked"
grep -Fq 'root.effectiveStatusPollInterval' "$qml" || fail "status timer does not use adaptive cadence"
grep -Fq '=== "paused" || root.mopidyPlaybackState === "stopped") ? 2000 : 1000' "$qml" || fail "paused/stopped cadence is not 2s with a 1s active fallback"
grep -Fq 'root.refreshMopidyStatus()' "$qml" || fail "user-triggered refresh path missing"

printf 'Mopidy combined status polling: OK\n'
