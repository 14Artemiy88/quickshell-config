#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { printf 'System Monitor performance contract: FAIL: %s\n' "$*" >&2; exit 1; }
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/runtime" "$TMP/proc/401" "$TMP/sysfs/eth0/device"

# All parallel workers share isolated state/cache files, just as overlapping
# System Monitor cycles share the user's runtime cache.
export XDG_RUNTIME_DIR="$TMP/runtime"
export TOP_APPS_PROC_ROOT="$TMP/proc"
export TOP_APPS_PROC_STAT="$TMP/proc/stat"
export PATH="$TMP/bin:$PATH"

# --- Top Apps CPU: process snapshot lock protects previous/current samples. ---
printf '%s (java) S 1 %s %s 0 0 0 0 0 0 0 100 20 0 0 20 0 1 0 %s 8192 4\n' \
    401 401 401 12345 > "$TMP/proc/401/stat"
printf '0::/user.slice/user-1000.slice/app-test.scope\n' > "$TMP/proc/401/cgroup"
printf 'cpu 100 0 100 100 0 0 0 0 0 0\n' > "$TOP_APPS_PROC_STAT"
source "$ROOT/scripts/system_monitor.d/top_apps.sh"
for i in {1..6}; do
    ( get_process_snapshot 1 > "$TMP/top-apps-$i.tsv" ) &
done
wait
for i in {1..6}; do
    snapshot="$(<"$TMP/top-apps-$i.tsv")"
    [[ -n "$snapshot" ]] || fail "Top Apps worker $i returned an empty snapshot"
    printf '%s\n' "$snapshot" | awk -F '\t' '$1 == "java" && $4 == 401 && $6 == "/user.slice/user-1000.slice/app-test.scope" { ok=1 } END { exit !ok }' \
        || fail "Top Apps worker $i lost comm/cgroup fields: $snapshot"
done
state_file="$XDG_RUNTIME_DIR/quickshell-top-apps-cpu-${UID}.tsv"
[[ -s "$state_file" ]] || fail 'Top Apps state was not published'
[[ "$(awk -F '\t' '$1 == "P" && $2 == 401 { n++ } END { print n+0 }' "$state_file")" -eq 1 ]] \
    || fail 'Top Apps state has a missing or duplicated process baseline'
[[ "$(awk -F '\t' '$1 == "C" { n++ } END { print n+0 }' "$state_file")" -eq 1 ]] \
    || fail 'Top Apps state has a missing or duplicated clock tick record'

# --- Network Stat: concurrent samples serialize counter read/commit. ---
source "$ROOT/scripts/system_monitor.d/common.sh"
source "$ROOT/scripts/system_monitor.d/network_stat.sh"
printf '2\n' > "$TMP/sysfs/eth0/ifindex"
printf '2\n' > "$TMP/sysfs/eth0/iflink"
cat > "$TMP/net-dev" <<'NETDEV'
Inter-|   Receive                                                |  Transmit
 face |bytes    packets errs drop fifo frame compressed multicast|bytes    packets errs drop fifo colls carrier compressed
 lo: 0 1 0 0 0 0 0 0 0 1 0 0 0 0 0 0
 eth0: 100000 1 0 0 0 0 0 0 200000 1 0 0 0 0 0 0
NETDEV
printf '100.00 100.00\n' > "$TMP/uptime"
for i in {1..6}; do
    ( get_network_stat "$TMP/network-stat.state" "$TMP/net-dev" "$TMP/uptime" "$TMP/sysfs" > "$TMP/network-stat-$i.json" ) &
done
wait
for i in {1..6}; do
    jq -e 'type == "object" and (.down|type)=="string" and (.up|type)=="string" and (.speed_down|type)=="string" and (.speed_up|type)=="string"' "$TMP/network-stat-$i.json" >/dev/null \
        || fail "Network Stat worker $i returned an invalid JSON contract"
done
[[ "$(wc -w < "$TMP/network-stat.state")" -eq 4 ]] || fail 'Network Stat state was torn or had an unexpected legacy shape'
[[ -e "$TMP/network-stat.state.totals.lock" ]] || fail 'Network Stat lock file was not created'

# --- Networks: many simultaneous expired-cache reads share one nmcli refresh. ---
source "$ROOT/scripts/system_monitor.d/network_connections.sh"
REAL_SLEEP="$(command -v sleep)"
export REAL_SLEEP
export NETWORK_PERF_NMCLI_LOG="$TMP/nmcli.log"
cat > "$TMP/bin/nmcli" <<'MOCK_NMCLI'
#!/usr/bin/env bash
set -euo pipefail
printf 'refresh\n' >> "$NETWORK_PERF_NMCLI_LOG"
"$REAL_SLEEP" 0.15
printf 'Office WiFi:wifi:wlan0\nVPN:wireguard:\n'
MOCK_NMCLI
chmod +x "$TMP/bin/nmcli"
: > "$NETWORK_PERF_NMCLI_LOG"
for i in {1..8}; do
    ( get_network_connections "$TMP/connections.json" "$TMP/connections.time" > "$TMP/connections-$i.json" ) &
done
wait
expected='[{"name":"Office WiFi","type":"󰖩","kind":"wifi","status":"on","device":"wlan0"},{"name":"VPN","type":"󰠥","kind":"wireguard","status":"off","device":""}]'
for i in {1..8}; do
    [[ "$(<"$TMP/connections-$i.json")" == "$expected" ]] \
        || fail "Networks worker $i returned an incomplete or inconsistent cache payload: $(<"$TMP/connections-$i.json")"
done
[[ "$(grep -c '^refresh$' "$NETWORK_PERF_NMCLI_LOG" || true)" -eq 1 ]] \
    || fail 'parallel Networks cache misses ran nmcli more than once'
_network_connections_read_cache "$TMP/connections.json" "$TMP/connections.time" \
    || fail 'published Networks cache could not be read'
jq -e 'length == 2 and .[0].name == "Office WiFi" and .[1].name == "VPN"' \
    <<< "$NETWORK_CONNECTIONS_CACHED_PAYLOAD" >/dev/null \
    || fail 'published Networks cache is not valid complete JSON'

# --- Volumes: stateless concurrent reads preserve the exact JSON payload. ---
cat > "$TMP/bin/pactl" <<'MOCK_PACTL'
#!/usr/bin/env bash
set -euo pipefail
[[ "${1:-}" == list && "${2:-}" == sink-inputs ]] || exit 2
printf 'Sink Input #42\n    Properties:\n        media.name = "Browser \\\"Music\\\""\n    Volume: front-left: 65536 / 100%% / 0.00 dB\n'
printf 'Sink Input #87\n    Properties:\n        media.name = "Video Player"\n    Volume: front-left: 32768 / 50%% / -18.06 dB\n'
MOCK_PACTL
chmod +x "$TMP/bin/pactl"
source "$ROOT/scripts/system_monitor.d/volumes.sh"
for i in {1..8}; do
    ( get_volumes > "$TMP/volumes-$i.json" ) &
done
wait
expected_volumes='[{"num":"42","value":"100","name":"Browser \"Music\""},{"num":"87","value":"50","name":"Video Player"}]'
for i in {1..8}; do
    actual="$(<"$TMP/volumes-$i.json")"
    [[ "$actual" == "$expected_volumes" ]] || fail "Volumes worker $i changed JSON escaping or fields: $actual"
    jq -e 'length == 2 and .[0].num == "42" and .[1].name == "Video Player"' "$TMP/volumes-$i.json" >/dev/null \
        || fail "Volumes worker $i returned invalid JSON"
done

# None of the stress tests should leak per-call intermediate files.
if find "$XDG_RUNTIME_DIR" -maxdepth 1 -type f \
    \( -name 'top-apps-snapshot.*.previous' -o -name 'top-apps-snapshot.*.state' \) \
    -print -quit | grep -q .; then
    fail 'Top Apps left a temporary snapshot file after parallel polls'
fi

printf 'System Monitor performance contract: concurrent Top Apps state, Network Stat sample serialization, Networks single-flight cache refresh and Volumes JSON contract: OK\n'
