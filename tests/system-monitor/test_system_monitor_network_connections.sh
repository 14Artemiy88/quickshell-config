#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/scripts/system_monitor.d/network_connections.sh"
fail() { echo "System monitor network connections: FAIL: $*" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin"
cat > "$TMP/bin/nmcli" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
[[ "${1:-}" == "-t" && "${2:-}" == "-e" && "${3:-}" == "yes" ]] || exit 2
[[ "${4:-}" == "-g" && "${5:-}" == "NAME,TYPE,DEVICE" && "${6:-}" == "c" ]] || exit 2
cat "$NMCLI_FIXTURE"
exit "${NMCLI_STATUS:-0}"
MOCK
chmod +x "$TMP/bin/nmcli"
# Resolve the real jq before prepending the stub directory, otherwise the
# wrapper can resolve itself and recurse indefinitely.
REAL_JQ="$(command -v jq)"
cat > "$TMP/bin/jq" <<'MOCK_JQ'
#!/usr/bin/env bash
printf 'jq\n' >> "$JQ_CALL_LOG"
exec "$REAL_JQ" "$@"
MOCK_JQ
chmod +x "$TMP/bin/jq"
JQ_CALL_LOG="$TMP/jq-calls.log"
PATH="$TMP/bin:$PATH"
# Exercise the production default independently of any caller environment.
unset NETWORK_CONNECTIONS_JSON_ENCODER NETWORK_CONNECTIONS_AWK_INPUT
export PATH REAL_JQ JQ_CALL_LOG

cat > "$TMP/nmcli-fixture.txt" <<'EOF_FIXTURE'
Home "Lab":wifi:wlp2s0
Research\: VLAN:802-11-wireless:wlp3s0
Quoted \\ Profile:802-3-ethernet:enp2s0
Tabbed	Name:wifi:wlp4s0
VPN:wireguard:
Saved WiFi:wifi:--
Tunnel:tun:tun0
Bridge:bridge:br0
Loopback:loopback:lo
Unknown Type:other:eth9
EOF_FIXTURE
CONTROL_NAME=$'Control\001backspace\bformfeed\fName'
printf '%s:wifi:wlp5s0\n' "$CONTROL_NAME" >> "$TMP/nmcli-fixture.txt"
export NMCLI_FIXTURE="$TMP/nmcli-fixture.txt"
: > "$JQ_CALL_LOG"
PROFILE_FILE="$TMP/default-profile.tsv"
: > "$PROFILE_FILE"
result="$(NETWORK_COLLECTOR_PROFILE_FILE="$PROFILE_FILE" \
    NETWORK_COLLECTOR_PROFILE_RUN_ID=default_input_check \
    NETWORK_COLLECTOR_PROFILE_KIND=network_connections \
    get_network_connections "$TMP/cache.json" "$TMP/cache-time")"
[[ ! -s "$JQ_CALL_LOG" ]] || fail "production AWK encoder unexpectedly invoked jq, got $(wc -l < "$JQ_CALL_LOG") calls"
grep -Fq $'default_input_check\tnetwork_connections\tconnections_awk_input_stream\t1' "$PROFILE_FILE" || fail 'production default is not direct nmcli streaming'
grep -Fq $'default_input_check\tnetwork_connections\tconnections_nmcli_stream_parse_us' "$PROFILE_FILE" || fail 'production default stream timing is missing'
printf '%s\n' "$result" | jq -e '
  length == 8 and
  .[0].name == "Home \"Lab\"" and .[0].type == "󰖩" and .[0].kind == "wifi" and .[0].status == "on" and .[0].device == "wlp2s0" and
  .[1].name == "Research: VLAN" and .[1].type == "" and .[1].kind == "802-11-wireless" and .[1].status == "on" and .[1].device == "wlp3s0" and
  .[2].name == "Quoted \\ Profile" and .[2].type == "󰈀" and .[2].kind == "802-3-ethernet" and .[2].status == "on" and .[2].device == "enp2s0" and
  .[3].name == "Tabbed\tName" and .[3].type == "󰖩" and .[3].kind == "wifi" and .[3].status == "on" and .[3].device == "wlp4s0" and
  .[4].name == "VPN" and .[4].type == "󰠥" and .[4].kind == "wireguard" and .[4].status == "off" and .[4].device == "" and
  .[5].name == "Saved WiFi" and .[5].type == "󰖩" and .[5].kind == "wifi" and .[5].status == "off" and .[5].device == "" and
  .[6].name == "Unknown Type" and .[6].type == "" and .[6].kind == "other" and .[6].status == "on" and .[6].device == "eth9"
' >/dev/null || fail "names, device status, or JSON escaping incorrect: $result"

# The production default is the one-pass AWK encoder. The jq implementation
# remains an explicit rollback/reference mode; both must emit byte-identical JSON.
: > "$JQ_CALL_LOG"
jq_result="$(NETWORK_CONNECTIONS_JSON_ENCODER=jq get_network_connections "$TMP/jq-cache.json" "$TMP/jq-cache-time")"
[[ "$(wc -l < "$JQ_CALL_LOG")" -eq 1 ]] || fail "explicit jq rollback should invoke jq once, got $(wc -l < "$JQ_CALL_LOG") calls"
printf '%s\n' "$result" > "$TMP/default-result.json"
printf '%s\n' "$jq_result" > "$TMP/jq-result.json"
cmp -s "$TMP/default-result.json" "$TMP/jq-result.json" || fail "production AWK encoder differs from jq: $result"

: > "$JQ_CALL_LOG"
awk_result="$(NETWORK_CONNECTIONS_JSON_ENCODER=awk get_network_connections "$TMP/awk-cache.json" "$TMP/awk-cache-time")"
[[ ! -s "$JQ_CALL_LOG" ]] || fail 'explicit AWK JSON encoder unexpectedly invoked jq on a successful miss'
printf '%s\n' "$result" > "$TMP/default-result.json"
printf '%s\n' "$awk_result" > "$TMP/awk-result.json"
cmp -s "$TMP/default-result.json" "$TMP/awk-result.json" || fail "explicit AWK encoder differs from production default: $awk_result"
jq -e --arg control "$CONTROL_NAME" 'type == "array" and length == 8 and .[7].name == $control and .[0].name == "Home \"Lab\"" and .[1].name == "Research: VLAN" and .[2].name == "Quoted \\ Profile" and .[3].name == "Tabbed\tName"' \
    <<< "$awk_result" >/dev/null || fail "AWK JSON encoder output failed JSON validation or altered values: $awk_result"

# Pipe and here-string remain explicit rollback/benchmark adapters. Both feed
# the same standalone encoder source and must preserve the production stream's
# byte-identical JSON output.
here_result="$(NETWORK_CONNECTIONS_AWK_INPUT=here_string get_network_connections "$TMP/here-cache.json" "$TMP/here-cache-time")"
printf '%s\n' "$result" > "$TMP/default-result.json"
printf '%s\n' "$here_result" > "$TMP/here-result.json"
cmp -s "$TMP/default-result.json" "$TMP/here-result.json" || fail 'here-string AWK input differs from pipe input'
PROFILE_FILE="$TMP/profile.tsv"
: > "$PROFILE_FILE"
NETWORK_COLLECTOR_PROFILE_FILE="$PROFILE_FILE" \
NETWORK_COLLECTOR_PROFILE_RUN_ID=here_input_check \
NETWORK_CONNECTIONS_AWK_INPUT=here_string \
    get_network_connections "$TMP/profile-here-cache.json" "$TMP/profile-here-time" >/dev/null
NETWORK_COLLECTOR_PROFILE_RUN_ID=pipe_input_check \
NETWORK_CONNECTIONS_AWK_INPUT=pipe \
    NETWORK_COLLECTOR_PROFILE_FILE="$PROFILE_FILE" \
    get_network_connections "$TMP/profile-pipe-cache.json" "$TMP/profile-pipe-time" >/dev/null
grep -Fq $'here_input_check\tnetwork_connections\tconnections_awk_input_here_string\t1' "$PROFILE_FILE" || fail 'here-string input profile event missing'
grep -Fq $'pipe_input_check\tnetwork_connections\tconnections_awk_input_pipe\t1' "$PROFILE_FILE" || fail 'pipe input profile event missing'

# Direct stream mode pipes timeout|nmcli into the same AWK encoder without
# capturing the complete nmcli listing in a Bash variable. Its output and
# parser count must match the captured-output pipe path exactly.
stream_result="$(NETWORK_CONNECTIONS_AWK_INPUT=stream get_network_connections "$TMP/stream-cache.json" "$TMP/stream-cache-time")"
printf '%s\n' "$result" > "$TMP/default-result.json"
printf '%s\n' "$stream_result" > "$TMP/stream-result.json"
cmp -s "$TMP/default-result.json" "$TMP/stream-result.json" || fail 'streaming AWK input differs from captured pipe input'
: > "$PROFILE_FILE"
NETWORK_COLLECTOR_PROFILE_FILE="$PROFILE_FILE" \
NETWORK_COLLECTOR_PROFILE_RUN_ID=stream_input_check \
NETWORK_COLLECTOR_PROFILE_KIND=network_connections \
NETWORK_CONNECTIONS_AWK_INPUT=stream \
    get_network_connections "$TMP/profile-stream-cache.json" "$TMP/profile-stream-cache-time" >/dev/null
grep -Fq $'stream_input_check\tnetwork_connections\tconnections_awk_input_stream\t1' "$PROFILE_FILE" || fail 'stream input profile event missing'
grep -Fq $'stream_input_check\tnetwork_connections\tconnections_nmcli_stream_parse_us' "$PROFILE_FILE" || fail 'stream combined stage timing missing'
grep -Fq $'stream_input_check\tnetwork_connections\tconnections_json_awk_encode\t1' "$PROFILE_FILE" || fail 'stream AWK encoder event missing'

# A nonzero nmcli exit after emitting partial output must be observed through
# pipefail. The partial AWK JSON is discarded and the previous valid cache is
# returned as stale data rather than exposing a truncated connection list.
STALE_JSON='[{"name":"Cached Safe","type":"wifi","kind":"wifi","status":"off","device":""}]'
printf 'v1\t1\t%s\n' "$STALE_JSON" > "$TMP/stream-stale-cache.json"
printf '%s\n' > "$TMP/nmcli-fixture.txt"
printf 'Partial Entry:wifi:wlan0\n' > "$TMP/nmcli-fixture.txt"
NMCLI_STATUS=7
export NMCLI_STATUS
stale_stream="$(NETWORK_CONNECTIONS_AWK_INPUT=stream NETWORK_CONNECTIONS_CACHE_TTL_SECONDS=2 get_network_connections "$TMP/stream-stale-cache.json" "$TMP/stream-stale-cache-time")"
[[ "$stale_stream" == "$STALE_JSON" ]] || fail "stream mode exposed partial nmcli output instead of stale cache: $stale_stream"
unset NMCLI_STATUS
cat > "$TMP/nmcli-fixture.txt" <<'EOF_FIXTURE'
Home "Lab":wifi:wlp2s0
Research\: VLAN:802-11-wireless:wlp3s0
Quoted \\ Profile:802-3-ethernet:enp2s0
Tabbed	Name:wifi:wlp4s0
VPN:wireguard:
Saved WiFi:wifi:--
Tunnel:tun:tun0
Bridge:bridge:br0
Loopback:loopback:lo
Unknown Type:other:eth9
EOF_FIXTURE
printf '%s:wifi:wlp5s0\n' "$CONTROL_NAME" >> "$TMP/nmcli-fixture.txt"
# jq rollback deliberately retains the captured-output reference path even
# when STREAM is requested; only the production AWK encoder uses streaming.
jq_stream_result="$(NETWORK_CONNECTIONS_JSON_ENCODER=jq NETWORK_CONNECTIONS_AWK_INPUT=stream get_network_connections "$TMP/jq-stream-cache.json" "$TMP/jq-stream-cache-time")"
[[ "$jq_stream_result" == "$jq_result" ]] || fail 'jq rollback changed when streaming input was requested'

# Streaming never falls back to an unbounded nmcli call when `timeout` is
# absent. Keep only the commands needed for the empty fallback/publication in
# PATH, deliberately omitting timeout and nmcli.
NO_TIMEOUT_PATH="$TMP/no-timeout-path"
mkdir -p "$NO_TIMEOUT_PATH"
for command_name in flock jq mv mktemp rm; do
    command_path="$(command -v "$command_name")"
    ln -s "$command_path" "$NO_TIMEOUT_PATH/$command_name"
done
: > "$PROFILE_FILE"
no_timeout_result="$(PATH="$NO_TIMEOUT_PATH" NETWORK_CONNECTIONS_AWK_INPUT=stream \
    NETWORK_COLLECTOR_PROFILE_FILE="$PROFILE_FILE" \
    NETWORK_COLLECTOR_PROFILE_RUN_ID=stream_no_timeout \
    NETWORK_COLLECTOR_PROFILE_KIND=network_connections \
    get_network_connections "$TMP/no-timeout-cache.json" "$TMP/no-timeout-cache-time")"
[[ "$no_timeout_result" == '[]' ]] || fail "stream path without timeout must return an empty fallback, got: $no_timeout_result"
grep -Fq $'stream_no_timeout\tnetwork_connections\tconnections_timeout_unavailable\t1' "$PROFILE_FILE" || fail 'stream path did not report missing timeout'

: > "$TMP/nmcli-empty.txt"
export NMCLI_FIXTURE="$TMP/nmcli-empty.txt"
: > "$JQ_CALL_LOG"
empty="$(get_network_connections "$TMP/empty-cache.json" "$TMP/empty-cache-time")"
[[ "$empty" == '[]' ]] || fail "empty nmcli output should return [], got: $empty"
[[ ! -s "$JQ_CALL_LOG" ]] || fail "empty list should not invoke jq, got $(wc -l < "$JQ_CALL_LOG") calls"
awk_empty="$(NETWORK_CONNECTIONS_JSON_ENCODER=awk get_network_connections "$TMP/awk-empty-cache.json" "$TMP/awk-empty-cache-time")"
[[ "$awk_empty" == '[]' ]] || fail "AWK encoder empty nmcli output should return [], got: $awk_empty"
[[ ! -s "$JQ_CALL_LOG" ]] || fail 'AWK encoder empty result unexpectedly invoked jq'

# The cached result must remain valid JSON as well.
_network_connections_read_cache "$TMP/empty-cache.json" "$TMP/empty-cache-time" || fail 'empty result cache could not be read'
jq -e 'type == "array" and length == 0' <<< "$NETWORK_CONNECTIONS_CACHED_PAYLOAD" >/dev/null || fail 'empty result was not cached as JSON'

echo 'System monitor Networks streaming AWK default, pipe rollback, jq rollback, input identity, stale fallback, escaping and parsing: OK'
