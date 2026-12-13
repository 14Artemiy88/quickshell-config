#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CONNECTIONS_SCRIPT="$ROOT/scripts/system_monitor.d/network_connections.sh"
source "$CONNECTIONS_SCRIPT"
fail() { echo "System monitor network timeout/overlap: FAIL: $*" >&2; exit 1; }

command -v timeout >/dev/null 2>&1 || fail 'GNU timeout is required to bound NetworkManager refreshes'
command -v jq >/dev/null 2>&1 || fail 'jq is required by the Networks collector'
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin"
PROCESS_LOG="$TMP/nmcli.log"
: > "$PROCESS_LOG"
export PROCESS_LOG
REAL_SLEEP="$(command -v sleep)"
cat > "$TMP/bin/nmcli" <<'MOCK_NMCLI'
#!/usr/bin/env bash
printf '%s\n' "${MOCK_NMCLI_MODE:-success}" >> "$PROCESS_LOG"
case "${MOCK_NMCLI_MODE:-success}" in
    hang)
        # Emit a partial record before hanging: failed/terminated output must
        # never be parsed as a successful partial connection list.
        printf 'partial:wifi:wlan0\n'
        exec "$REAL_SLEEP" 10
        ;;
    success)
        "$REAL_SLEEP" "${MOCK_NMCLI_SLEEP:-0}"
        printf 'Office WiFi:wifi:wlan0\n'
        ;;
    fail)
        printf 'ignored:partial:wlan0\n'
        exit 8
        ;;
    *) exit 9 ;;
esac
MOCK_NMCLI
chmod +x "$TMP/bin/nmcli"
export REAL_SLEEP
PATH="$TMP/bin:$PATH"
export PATH
export NETWORK_CONNECTIONS_NMCLI_TIMEOUT=0.2s
PROFILE="$TMP/profile.tsv"
: > "$PROFILE"
export NETWORK_COLLECTOR_PROFILE_FILE="$PROFILE"
export NETWORK_COLLECTOR_PROFILE_RUN_ID=timeout-stale
export NETWORK_COLLECTOR_PROFILE_KIND=connections_cache_miss

CACHE="$TMP/cache.json"
CACHE_TIME="$TMP/cache-time"
OLD='[{"name":"last known WiFi","type":"wifi","kind":"wifi","status":"on","device":"wlan0"}]'
now="${EPOCHSECONDS:-$(date +%s)}"
printf '%s\n' "$OLD" > "$CACHE"
printf '%s\n' "$((now - 10))" > "$CACHE_TIME"
export MOCK_NMCLI_MODE=hang
# The inner 0.2s deadline must finish comfortably before the outer guard.
result="$(timeout 3s bash -c 'source "$1"; get_network_connections "$2" "$3"' _ "$CONNECTIONS_SCRIPT" "$CACHE" "$CACHE_TIME")" || fail 'hung nmcli exceeded the outer 3s guard'
[[ "$result" == "$OLD" ]] || fail "partial output replaced stale cache after timeout: $result"
[[ "$(grep -c '^hang$' "$PROCESS_LOG" || true)" -eq 1 ]] || fail 'timeout path did not invoke nmcli exactly once'
grep -q $'^timeout-stale\tconnections_cache_miss\texec_timeout\t1$' "$PROFILE" || fail 'timeout wrapper launch was not profiled'
grep -q $'^timeout-stale\tconnections_cache_miss\texec_nmcli\t1$' "$PROFILE" || fail 'nmcli launch was not profiled'
grep -q $'^timeout-stale\tconnections_cache_miss\tconnections_nmcli_timeout\t1$' "$PROFILE" || fail 'nmcli timeout event was not profiled'
grep -q $'^timeout-stale\tconnections_cache_miss\tconnections_stale_fallback\t1$' "$PROFILE" || fail 'stale-cache fallback was not profiled'
_network_connections_read_cache "$CACHE" "$CACHE_TIME" || fail 'timeout fallback did not publish a readable cache'
refreshed_at="$NETWORK_CONNECTIONS_CACHED_AT"
[[ "$refreshed_at" =~ ^[0-9]+$ ]] && (( refreshed_at >= now - 1 )) || fail 'timeout fallback did not establish a short retry cooldown'
# The preserved payload and its refreshed cooldown must produce a fast hit,
# with no second NetworkManager request.
result="$(get_network_connections "$CACHE" "$CACHE_TIME")"
[[ "$result" == "$OLD" ]] || fail 'post-timeout cache hit did not retain the last known connection'
[[ "$(grep -c '^hang$' "$PROCESS_LOG" || true)" -eq 1 ]] || fail 'cache cooldown launched another nmcli request'

# A first-run timeout without any valid payload returns [] and still publishes
# a short cooldown, rather than repeatedly hammering an unavailable daemon.
EMPTY_CACHE="$TMP/empty-cache.json"
EMPTY_TIME="$TMP/empty-cache-time"
: > "$PROCESS_LOG"
result="$(timeout 3s bash -c 'source "$1"; get_network_connections "$2" "$3"' _ "$CONNECTIONS_SCRIPT" "$EMPTY_CACHE" "$EMPTY_TIME")" || fail 'first-run timeout exceeded the outer guard'
[[ "$result" == '[]' ]] || fail "first-run timeout should return []: $result"
_network_connections_read_cache "$EMPTY_CACHE" "$EMPTY_TIME" || fail 'first-run timeout did not write a readable retry cooldown'
[[ "$NETWORK_CONNECTIONS_CACHED_AT" =~ ^[0-9]+$ ]] || fail 'first-run timeout cache timestamp is invalid'

# A failed (non-timeout) nmcli refresh also preserves valid stale data.
FAIL_CACHE="$TMP/fail-cache.json"
FAIL_TIME="$TMP/fail-cache-time"
printf '%s\n' "$OLD" > "$FAIL_CACHE"
printf '%s\n' "$((now - 10))" > "$FAIL_TIME"
export MOCK_NMCLI_MODE=fail
result="$(get_network_connections "$FAIL_CACHE" "$FAIL_TIME")"
[[ "$result" == "$OLD" ]] || fail 'non-timeout nmcli failure discarded the last known cache'

# Two concurrent expired-cache readers must share one refresh under flock and
# receive the same completed JSON payload after the first writer publishes it.
unset NETWORK_COLLECTOR_PROFILE_FILE NETWORK_COLLECTOR_PROFILE_RUN_ID NETWORK_COLLECTOR_PROFILE_KIND
CONCURRENT_CACHE="$TMP/concurrent-cache.json"
CONCURRENT_TIME="$TMP/concurrent-cache-time"
OUT1="$TMP/out-1.json"
OUT2="$TMP/out-2.json"
: > "$PROCESS_LOG"
export MOCK_NMCLI_MODE=success MOCK_NMCLI_SLEEP=0.3 NETWORK_CONNECTIONS_NMCLI_TIMEOUT=2s
(
    source "$CONNECTIONS_SCRIPT"
    get_network_connections "$CONCURRENT_CACHE" "$CONCURRENT_TIME" > "$OUT1"
) &
pid1=$!
(
    source "$CONNECTIONS_SCRIPT"
    get_network_connections "$CONCURRENT_CACHE" "$CONCURRENT_TIME" > "$OUT2"
) &
pid2=$!
wait "$pid1" || fail 'first concurrent cache reader failed'
wait "$pid2" || fail 'second concurrent cache reader failed'
expected='[{"name":"Office WiFi","type":"󰖩","kind":"wifi","status":"on","device":"wlan0"}]'
[[ "$(<"$OUT1")" == "$expected" ]] || fail "first concurrent reader returned unexpected payload: $(<"$OUT1")"
[[ "$(<"$OUT2")" == "$expected" ]] || fail "second concurrent reader returned unexpected payload: $(<"$OUT2")"
[[ "$(grep -c '^success$' "$PROCESS_LOG" || true)" -eq 1 ]] || fail 'concurrent cache misses launched more than one nmcli refresh'

# Network Stat has an equivalent lock around its counter read/compute/commit
# cycle, while the Quickshell owner prevents overlapping top-level processes.
STAT_SOURCE="$ROOT/scripts/system_monitor.d/network_stat.sh"
MONITOR_QML="$ROOT/services/SystemMonitor.qml"
grep -Fq 'flock -x 9' "$STAT_SOURCE" || fail 'Network Stat lock missing'
grep -Fq 'exec 9>>"${total_state_file}.lock"' "$STAT_SOURCE" || fail 'Network Stat lock file missing'
grep -Fq 'onTriggered: root.startProcess()' "$MONITOR_QML" || fail 'SystemMonitor timer bypasses the single-flight process starter'
grep -Fq '!root.enabled || proc.running || root.stopPending' "$MONITOR_QML" || fail 'SystemMonitor starter can overlap or restart before prior stdout closes'
grep -Fq 'root.startProcess()' "$MONITOR_QML" || fail 'SystemMonitor setting sync does not use the single-flight process starter'

echo 'System monitor network timeout/overlap: OK (bounded nmcli, stale fallback, cooldown, single-flight, Network Stat lock, QML process guard)'
