#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
cava_owner_pid=""
weather_owner_pid=""
monitor_owner_pid=""
unrelated_pid=""
cleanup() {
    for marker in \
        "${MULTI_CAVA_PID_FILE:-}" "${MULTI_CAVA_AWK_PID_FILE:-}" \
        "${MULTI_WEATHER_CURL_PID_FILE:-}" "${MULTI_WEATHER_JQ_PID_FILE:-}" \
        "${MULTI_MONITOR_CHILD_PID_FILE:-}"; do
        [[ -n "$marker" && -s "$marker" ]] || continue
        child_pid="$(<"$marker")"
        [[ "$child_pid" =~ ^[0-9]+$ ]] || continue
        kill -KILL "$child_pid" 2>/dev/null || true
    done
    for pid in "$cava_owner_pid" "$weather_owner_pid" "$monitor_owner_pid"; do
        [[ -z "$pid" ]] || kill -TERM "$pid" 2>/dev/null || true
    done
    for pid in "$cava_owner_pid" "$weather_owner_pid" "$monitor_owner_pid"; do
        [[ -z "$pid" ]] || wait "$pid" 2>/dev/null || true
    done
    [[ -z "$unrelated_pid" ]] || kill "$unrelated_pid" 2>/dev/null || true
    [[ -z "$unrelated_pid" ]] || wait "$unrelated_pid" 2>/dev/null || true
    rm -rf -- "$TMP"
}
trap cleanup EXIT
fail() { printf 'Multi-service shutdown: FAIL: %s\n' "$*" >&2; exit 1; }

mkdir -p "$TMP/bin" "$TMP/shared" "$TMP/config" "$TMP/data" "$TMP/state" \
    "$TMP/cache" "$TMP/home" "$TMP/runtime" "$TMP/system-monitor/system_monitor.d"
printf '%s\n' '{"weatherToken":"test-token"}' > "$TMP/config/secrets.json"
printf 'shared-temp-sentinel\n' > "$TMP/shared/sentinel"
real_awk="$(command -v awk)"
real_jq="$(command -v jq)"
real_sleep="$(command -v sleep)"
cat > "$TMP/bin/cava" <<'MOCK_CAVA'
#!/usr/bin/env bash
trap '' TERM
printf '%s\n' "$BASHPID" > "$MULTI_CAVA_PID_FILE"
exec "$MULTI_REAL_SLEEP" 30
MOCK_CAVA
cat > "$TMP/bin/awk" <<'MOCK_AWK'
#!/usr/bin/env bash
printf '%s\n' "$BASHPID" > "$MULTI_CAVA_AWK_PID_FILE"
exec "$MULTI_REAL_AWK" "$@"
MOCK_AWK
cat > "$TMP/bin/curl" <<'MOCK_CURL'
#!/usr/bin/env bash
IFS= read -r request_header || exit 90
[[ "$request_header" == 'X-Gismeteo-Token: '* ]] || exit 91
trap '' TERM
printf '%s\n' "$BASHPID" > "$MULTI_WEATHER_CURL_PID_FILE"
exec "$MULTI_REAL_SLEEP" 30
MOCK_CURL
cat > "$TMP/bin/jq" <<'MOCK_JQ'
#!/usr/bin/env bash
if [[ " $* " == *' -rs '* ]]; then
    printf 'test-token'
    exit 0
fi
printf '%s\n' "$BASHPID" > "$MULTI_WEATHER_JQ_PID_FILE"
exec "$MULTI_REAL_JQ" "$@"
MOCK_JQ
chmod +x "$TMP/bin/cava" "$TMP/bin/awk" "$TMP/bin/curl" "$TMP/bin/jq"

# Isolated System Monitor copy: a collector ignores TERM so the supervisor
# must escalate only within its own collector process group.
cp "$ROOT/scripts/system_monitor" "$TMP/system-monitor/system_monitor"
: > "$TMP/system-monitor/env"
cat > "$TMP/system-monitor/system_monitor.d/common.sh" <<'STUB_COMMON'
system_monitor_assemble_payload() { printf '{}\n'; }
STUB_COMMON
cat > "$TMP/system-monitor/system_monitor.d/network_stat.sh" <<'STUB_NET_STAT'
get_network_stat() {
    (
        trap '' TERM
        printf '%s\n' "$MULTI_MONITOR_CHILD_PID_FILE" > /dev/null
        printf '%s\n' "$BASHPID" > "$MULTI_MONITOR_CHILD_PID_FILE"
        exec "$MULTI_REAL_SLEEP" 30
    ) &
    wait "$!"
}
STUB_NET_STAT
: > "$TMP/system-monitor/system_monitor.d/top_apps.sh"
: > "$TMP/system-monitor/system_monitor.d/volumes.sh"
: > "$TMP/system-monitor/system_monitor.d/network_connections.sh"

export TMPDIR="$TMP/shared"
export PATH="$TMP/bin:$PATH"
export MULTI_REAL_AWK="$real_awk" MULTI_REAL_JQ="$real_jq" MULTI_REAL_SLEEP="$real_sleep"
export MULTI_CAVA_PID_FILE="$TMP/cava.pid" MULTI_CAVA_AWK_PID_FILE="$TMP/cava-awk.pid"
export MULTI_WEATHER_CURL_PID_FILE="$TMP/weather-curl.pid" MULTI_WEATHER_JQ_PID_FILE="$TMP/weather-jq.pid"
export MULTI_MONITOR_CHILD_PID_FILE="$TMP/monitor-child.pid"

"$ROOT/scripts/cava" 75 30 > "$TMP/cava.out" 2> "$TMP/cava.err" &
cava_owner_pid=$!
HOME="$TMP/home" QS_PROJECT_DIR="$ROOT" QS_CONFIG_DIR="$TMP/config" \
QS_DATA_DIR="$TMP/data" QS_STATE_DIR="$TMP/state" QS_CACHE_DIR="$TMP/cache" \
XDG_RUNTIME_DIR="$TMP/runtime" TMPDIR="$TMP/shared" \
    "$ROOT/scripts/weather" now --force > "$TMP/weather.out" 2> "$TMP/weather.err" &
weather_owner_pid=$!
XDG_RUNTIME_DIR="$TMP/runtime" TMPDIR="$TMP/shared" \
    "$TMP/system-monitor/system_monitor" 0 1 0 0 > "$TMP/monitor.out" 2> "$TMP/monitor.err" &
monitor_owner_pid=$!

for _ in {1..300}; do
    [[ -s "$MULTI_CAVA_PID_FILE" && -s "$MULTI_CAVA_AWK_PID_FILE" \
        && -s "$MULTI_WEATHER_CURL_PID_FILE" && -s "$MULTI_WEATHER_JQ_PID_FILE" \
        && -s "$MULTI_MONITOR_CHILD_PID_FILE" ]] && break
    command -p sleep 0.01
done
for marker in "$MULTI_CAVA_PID_FILE" "$MULTI_CAVA_AWK_PID_FILE" \
    "$MULTI_WEATHER_CURL_PID_FILE" "$MULTI_WEATHER_JQ_PID_FILE" "$MULTI_MONITOR_CHILD_PID_FILE"; do
    [[ -s "$marker" ]] || fail "service did not publish child PID: ${marker##*/}"
done

cava_pid="$(<"$MULTI_CAVA_PID_FILE")"
cava_awk_pid="$(<"$MULTI_CAVA_AWK_PID_FILE")"
weather_curl_pid="$(<"$MULTI_WEATHER_CURL_PID_FILE")"
weather_jq_pid="$(<"$MULTI_WEATHER_JQ_PID_FILE")"
monitor_child_pid="$(<"$MULTI_MONITOR_CHILD_PID_FILE")"
[[ -n "$(find "$TMP/shared" -mindepth 1 -maxdepth 1 -type d -name 'qsw-cava.*' -print -quit)" ]] \
    || fail 'CAVA private directory was not created in shared TMPDIR'
[[ -n "$(find "$TMP/shared" -mindepth 1 -maxdepth 1 -type d -name 'qsw-weather.*' -print -quit)" ]] \
    || fail 'Weather private directory was not created in shared TMPDIR'
shopt -s nullglob
monitor_temp_files=(
    "$TMP/shared"/.qsw-system-monitor-*.top
    "$TMP/shared"/.qsw-system-monitor-*.net
    "$TMP/shared"/.qsw-system-monitor-*.vol
    "$TMP/shared"/.qsw-system-monitor-*.netw
)
[[ "${#monitor_temp_files[@]}" -eq 4 ]] \
    || fail "System Monitor must reserve four private temp files in shared TMPDIR (found ${#monitor_temp_files[@]})"
monitor_temp_prefix="${monitor_temp_files[0]%.*}"
for monitor_temp_file in "${monitor_temp_files[@]}"; do
    [[ "${monitor_temp_file%.*}" == "$monitor_temp_prefix" ]] \
        || fail 'System Monitor temp files do not share one unique invocation prefix'
done

# Keep an unrelated process alive while all three service owners shut down.
sleep 30 &
unrelated_pid=$!
shutdown_started=$SECONDS
kill -TERM "$cava_owner_pid" "$weather_owner_pid" "$monitor_owner_pid"
for owner in cava weather monitor; do
    case "$owner" in
        cava) pid="$cava_owner_pid" ;;
        weather) pid="$weather_owner_pid" ;;
        monitor) pid="$monitor_owner_pid" ;;
    esac
    if wait "$pid"; then
        fail "$owner owner ignored SIGTERM"
    else
        status=$?
        [[ "$status" -eq 143 ]] || fail "$owner owner exited with $status instead of 143"
    fi
    case "$owner" in
        cava) cava_owner_pid="" ;;
        weather) weather_owner_pid="" ;;
        monitor) monitor_owner_pid="" ;;
    esac
done

pid_active() {
    local pid="$1" stat_line rest state
    [[ -r "/proc/$pid/stat" ]] || return 1
    IFS= read -r stat_line < "/proc/$pid/stat" || return 1
    rest="${stat_line##*) }"
    read -r state _ <<< "$rest"
    [[ "$state" != Z ]]
}
for pid in "$cava_pid" "$cava_awk_pid" "$weather_curl_pid" "$weather_jq_pid" "$monitor_child_pid"; do
    pid_active "$pid" && fail "child process $pid survived multi-service shutdown"
done
[[ $((SECONDS - shutdown_started)) -lt 5 ]] || fail 'simultaneous service shutdown exceeded five seconds'
[[ -s "$TMP/shared/sentinel" ]] || fail 'one service removed the shared TMPDIR or another service resource'
[[ "$(<"$TMP/shared/sentinel")" == 'shared-temp-sentinel' ]] || fail 'shared TMPDIR sentinel changed'
if find "$TMP/shared" -mindepth 1 -maxdepth 1 -type d -print -quit | grep -q .; then
    find "$TMP/shared" -mindepth 1 -maxdepth 1 -type d -print >&2
    fail 'one or more services left private temporary directories behind'
fi
if find "$TMP/shared" -mindepth 1 -maxdepth 1 -type f -name '.qsw-system-monitor-*' -print -quit | grep -q .; then
    find "$TMP/shared" -mindepth 1 -maxdepth 1 -type f -name '.qsw-system-monitor-*' -print >&2
    fail 'System Monitor left private temporary files behind'
fi
kill -0 "$unrelated_pid" 2>/dev/null || fail 'service shutdown killed an unrelated process'
kill "$unrelated_pid" 2>/dev/null || true
wait "$unrelated_pid" 2>/dev/null || true
unrelated_pid=""

printf 'Multi-service shutdown: CAVA, Weather and System Monitor stop independently; shared TMPDIR remains clean: OK\n'
