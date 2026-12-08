#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
cleanup() {
    if [[ -n "${weather_pid:-}" ]]; then
        kill -TERM "$weather_pid" 2>/dev/null || true
        wait "$weather_pid" 2>/dev/null || true
    fi
    if [[ -n "${curl_pid:-}" ]]; then
        kill -KILL "$curl_pid" 2>/dev/null || true
    fi
    rm -rf -- "$TMP"
}
trap cleanup EXIT
fail() { printf 'Weather stubborn-child shutdown: FAIL: %s\n' "$*" >&2; exit 1; }

mkdir -p "$TMP/bin" "$TMP/config" "$TMP/data" "$TMP/state" "$TMP/cache" "$TMP/home" "$TMP/runtime"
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
IFS= read -r request_header || exit 90
[[ "$request_header" == 'X-Gismeteo-Token: '* ]] || exit 91
trap '' TERM
printf '%s\n' "$BASHPID" > "$WEATHER_TEST_CURL_PID_FILE"
exec "$WEATHER_TEST_REAL_SLEEP" 30
MOCK_CURL
chmod +x "$TMP/bin/jq" "$TMP/bin/curl"

HOME="$TMP/home" QS_PROJECT_DIR="$ROOT" QS_CONFIG_DIR="$TMP/config" \
QS_DATA_DIR="$TMP/data" QS_STATE_DIR="$TMP/state" QS_CACHE_DIR="$TMP/cache" \
XDG_RUNTIME_DIR="$TMP/runtime" TMPDIR="$TMP" PATH="$TMP/bin:$PATH" \
WEATHER_TEST_JQ_PID_FILE="$TMP/jq.pid" WEATHER_TEST_CURL_PID_FILE="$TMP/curl.pid" \
WEATHER_TEST_REAL_JQ="$real_jq" WEATHER_TEST_REAL_SLEEP="$real_sleep" \
    "$ROOT/scripts/weather" now --force > "$TMP/output" 2> "$TMP/error" &
weather_pid=$!
for _ in {1..300}; do
    [[ -s "$TMP/curl.pid" && -s "$TMP/jq.pid" ]] && break
    command -p sleep 0.01
done
[[ -s "$TMP/curl.pid" && -s "$TMP/jq.pid" ]] || fail 'curl and jq children did not start'
curl_pid="$(<"$TMP/curl.pid")"
jq_pid="$(<"$TMP/jq.pid")"
if ! find "$TMP" -maxdepth 1 -type d -name 'qsw-weather.*' -print -quit | grep -q .; then
    fail 'Weather private FIFO directory was not created'
fi

shutdown_started=$SECONDS
kill -TERM "$weather_pid"
if wait "$weather_pid"; then
    fail 'Weather entry point ignored SIGTERM'
else
    status=$?
    [[ "$status" -eq 143 ]] || fail "entry point exited with $status instead of 143"
fi
weather_pid=""
for child_pid in "$curl_pid" "$jq_pid"; do
    if kill -0 "$child_pid" 2>/dev/null; then
        fail "Weather fetch child $child_pid survived bounded shutdown"
    fi
done
[[ $((SECONDS - shutdown_started)) -lt 3 ]] || fail 'shutdown exceeded bounded grace'
if find "$TMP" -maxdepth 1 -type d -name 'qsw-weather.*' -print -quit | grep -q .; then
    fail 'Weather private FIFO/response directory remained after shutdown'
fi

printf 'Weather stubborn-child shutdown: TERM-ignoring curl is killed, jq reaped, FIFOs removed: OK\n'
