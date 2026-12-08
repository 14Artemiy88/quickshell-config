#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
fail() { printf 'Weather shutdown cleanup: FAIL: %s\n' "$*" >&2; exit 1; }

mkdir -p "$TMP/bin" "$TMP/config" "$TMP/data" "$TMP/state" "$TMP/cache/weather" "$TMP/home" "$TMP/runtime"
printf '%s\n' '{"weatherToken":"test-token"}' > "$TMP/config/secrets.json"
real_jq="$(command -v jq)"
real_sleep="$(command -v sleep)"
cat > "$TMP/bin/jq" <<'MOCK_JQ'
#!/usr/bin/env bash
if [[ " $* " == *' -rs '* ]]; then
    printf 'test-token'
    exit 0
fi
printf '%s\n' "$BASHPID" > "$WEATHER_TEST_JQ_PID_FILE"
exec "$WEATHER_TEST_REAL_JQ" "$@"
MOCK_JQ
cat > "$TMP/bin/curl" <<'MOCK_CURL'
#!/usr/bin/env bash
printf '%s\n' "$BASHPID" > "$WEATHER_TEST_CURL_PID_FILE"
exec "$WEATHER_TEST_REAL_SLEEP" 30
MOCK_CURL
chmod +x "$TMP/bin/jq" "$TMP/bin/curl"

HOME="$TMP/home" \
QS_PROJECT_DIR="$ROOT" QS_CONFIG_DIR="$TMP/config" QS_DATA_DIR="$TMP/data" \
QS_STATE_DIR="$TMP/state" QS_CACHE_DIR="$TMP/cache" XDG_RUNTIME_DIR="$TMP/runtime" \
TMPDIR="$TMP" PATH="$TMP/bin:$PATH" \
WEATHER_TEST_JQ_PID_FILE="$TMP/jq.pid" WEATHER_TEST_CURL_PID_FILE="$TMP/curl.pid" \
WEATHER_TEST_REAL_JQ="$real_jq" WEATHER_TEST_REAL_SLEEP="$real_sleep" \
    "$ROOT/scripts/weather" now --force > "$TMP/output" 2> "$TMP/error" &
weather_pid=$!

for _ in {1..300}; do
    [[ -s "$TMP/curl.pid" && -s "$TMP/jq.pid" ]] && break
    command -p sleep 0.01
done
[[ -s "$TMP/curl.pid" ]] || fail 'curl process did not start'
[[ -s "$TMP/jq.pid" ]] || fail 'jq response parser did not start'
curl_pid="$(<"$TMP/curl.pid")"
jq_pid="$(<"$TMP/jq.pid")"

kill -TERM "$weather_pid"
if wait "$weather_pid"; then
    fail 'weather entry point ignored SIGTERM'
else
    status=$?
    [[ "$status" -eq 143 ]] || fail "entry point exited with $status instead of 143"
fi
for child_pid in "$curl_pid" "$jq_pid"; do
    if kill -0 "$child_pid" 2>/dev/null; then
        fail "weather fetch child $child_pid survived shutdown"
    fi
done
if find "$TMP" -maxdepth 1 -type d -name 'qsw-weather.*' -print -quit | grep -q .; then
    fail 'private weather FIFO/response directory remained after shutdown'
fi

printf 'Weather shutdown cleanup: curl/jq children are stopped and reaped, FIFOs removed: OK\n'
