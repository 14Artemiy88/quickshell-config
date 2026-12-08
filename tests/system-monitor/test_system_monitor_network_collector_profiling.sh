#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/scripts/system_monitor.d/common.sh"
source "$ROOT/scripts/system_monitor.d/network_stat.sh"
source "$ROOT/scripts/system_monitor.d/network_connections.sh"
fail() { echo "System monitor network collector profiling: FAIL: $*" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/sysfs/eth0/device"
printf '2\n' > "$TMP/sysfs/eth0/ifindex"
printf '2\n' > "$TMP/sysfs/eth0/iflink"
cat > "$TMP/net-dev" <<'EOF_DEV'
Inter-|   Receive                                                |  Transmit
 face |bytes    packets errs drop fifo frame compressed multicast|bytes    packets errs drop fifo colls carrier compressed
 lo: 0 1 0 0 0 0 0 0 0 1 0 0 0 0 0 0
 eth0: 123456 1 0 0 0 0 0 0 654321 1 0 0 0 0 0 0
EOF_DEV
printf '100.00 100.00\n' > "$TMP/uptime"
PROFILE="$TMP/profile.tsv"
: > "$PROFILE"

# The hooks are fully dormant when the opt-in profile variables are absent.
unset NETWORK_COLLECTOR_PROFILE_FILE NETWORK_COLLECTOR_PROFILE_RUN_ID NETWORK_COLLECTOR_PROFILE_KIND || true
plain_stat="$(get_network_stat "$TMP/plain-stat" "$TMP/net-dev" "$TMP/uptime" "$TMP/sysfs")"
[[ ! -s "$PROFILE" ]] || fail 'Network Stat wrote profiling data without opt-in'

# With opt-in, profile events are recorded but collector JSON stays identical.
export NETWORK_COLLECTOR_PROFILE_FILE="$PROFILE"
export NETWORK_COLLECTOR_PROFILE_RUN_ID=stat-1
export NETWORK_COLLECTOR_PROFILE_KIND=network_stat
profiled_stat="$(get_network_stat "$TMP/profiled-stat" "$TMP/net-dev" "$TMP/uptime" "$TMP/sysfs")"
[[ "$profiled_stat" == "$plain_stat" ]] || fail 'profiling changed Network Stat JSON output'
grep -q $'^stat-1\tnetwork_stat\tnetwork_stat_refresh\t1$' "$PROFILE" || fail 'Network Stat refresh event missing'
grep -q $'^stat-1\tnetwork_stat\tnetwork_stat_netdev_lines\t4$' "$PROFILE" || fail 'Network Stat /proc/net/dev line count missing'
grep -q $'^stat-1\tnetwork_stat\texec_flock\t1$' "$PROFILE" || fail 'Network Stat lock command count missing'
grep -q $'^stat-1\tnetwork_stat\texec_mktemp\t1$' "$PROFILE" || fail 'Network Stat tempfile command count missing'
if [[ "${EPOCHREALTIME:-}" =~ ^[0-9]+\.[0-9]+$ ]]; then
    grep -q $'^stat-1\tnetwork_stat\tnetwork_stat_proc_net_dev_scan_us\t[0-9][0-9]*$' "$PROFILE" || fail 'Network Stat internal timings missing on EPOCHREALTIME Bash'
fi

# Mock nmcli to verify the refresh path without touching NetworkManager state.
cat > "$TMP/bin/nmcli" <<'MOCK_NMCLI'
#!/usr/bin/env bash
if [[ -n "${NMCLI_XDG_LOG:-}" ]]; then printf '%s' "${XDG_RUNTIME_DIR:-<unset>}" > "$NMCLI_XDG_LOG"; fi
printf 'Office WiFi:wifi:wlp2s0\nVPN:wireguard:\n'
MOCK_NMCLI
chmod +x "$TMP/bin/nmcli"
ORIGINAL_XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-<unset>}"
export NMCLI_XDG_LOG="$TMP/nmcli-xdg.log"
REAL_PATH="$PATH"
PATH="$TMP/bin:$PATH"
export PATH
unset NETWORK_COLLECTOR_PROFILE_FILE NETWORK_COLLECTOR_PROFILE_RUN_ID NETWORK_COLLECTOR_PROFILE_KIND
before_plain_connections_lines="$(wc -l < "$PROFILE")"
plain_connections="$(get_network_connections "$TMP/plain-connections.json" "$TMP/plain-connections.time")"
[[ "$plain_connections" == *'Office WiFi'* && "$plain_connections" == *'wireguard'* ]] || fail "mock nmcli output was not parsed: $plain_connections"
[[ "$(wc -l < "$PROFILE")" -eq "$before_plain_connections_lines" ]] || fail 'Networks wrote profiling data without opt-in'
export NETWORK_COLLECTOR_PROFILE_FILE="$PROFILE"
export NETWORK_COLLECTOR_PROFILE_RUN_ID=miss-1
export NETWORK_COLLECTOR_PROFILE_KIND=connections_cache_miss
profiled_connections="$(get_network_connections "$TMP/profiled-connections.json" "$TMP/profiled-connections.time")"
[[ "$profiled_connections" == "$plain_connections" ]] || fail 'profiling changed NetworkManager JSON output'
grep -q $'^miss-1\tconnections_cache_miss\tconnections_cache_fast_miss\t1$' "$PROFILE" || fail 'cache miss event missing'
grep -q $'^miss-1\tconnections_cache_miss\texec_timeout\t1$' "$PROFILE" || fail 'timeout launch count missing'
grep -q $'^miss-1\tconnections_cache_miss\texec_nmcli\t1$' "$PROFILE" || fail 'nmcli launch count missing'
grep -q $'^miss-1\tconnections_cache_miss\texec_awk\t1$' "$PROFILE" || fail 'awk launch count missing'
grep -q $'^miss-1\tconnections_cache_miss\texec_jq\t1$' "$PROFILE" || fail 'jq launch count missing'
grep -q $'^miss-1\tconnections_cache_miss\tconnections_parsed_entries\t2$' "$PROFILE" || fail 'parsed connection count should report two rows'

# A populated, fresh cache must be recognized as a hit (fast path on modern
# Bash, locked recheck on older Bash without EPOCHSECONDS).
now="${EPOCHSECONDS:-}"
[[ "$now" =~ ^[0-9]+$ ]] || now="$(date +%s)"
# Pin Bash's clock for this fixture so a fresh timestamp cannot cross the
# two-second TTL boundary while the assertion runs.
EPOCHSECONDS="$now"
export EPOCHSECONDS
printf '%s\n' "$now" > "$TMP/profiled-connections.time"
export NETWORK_COLLECTOR_PROFILE_RUN_ID=hit-1
export NETWORK_COLLECTOR_PROFILE_KIND=connections_cache_hit
hit_result="$(get_network_connections "$TMP/profiled-connections.json" "$TMP/profiled-connections.time")"
[[ "$hit_result" == "$plain_connections" ]] || fail 'fresh cache hit changed connection payload'
if grep -q $'^hit-1\tconnections_cache_hit\tconnections_cache_fast_hit\t1$' "$PROFILE"; then
    ! grep -q $'^hit-1\tconnections_cache_hit\texec_' "$PROFILE" || fail 'fast cache hit launched an external process'
elif grep -q $'^hit-1\tconnections_cache_hit\tconnections_cache_recheck_hit\t1$' "$PROFILE"; then
    : # Older Bash uses the locked recheck and may launch date/flock.
else
    fail 'fresh cache hit was not classified as a fast or locked cache hit'
fi

# Exercise the old-Bash clock branch without requiring a second Bash binary.
# The collector hooks then omit per-stage timers and the CLI measures only
# whole-call wall time, keeping date subprocesses outside the collector loops.
NETWORK_COLLECTOR_PROFILE_RUNS=1 NETWORK_COLLECTOR_PROFILE_WARMUPS=0 \
NETWORK_COLLECTOR_PROFILE_FORCE_DATE=1 \
    "$ROOT/scripts/diagnostics/profile-network-collectors" > "$TMP/forced-date-profile.txt"
grep -q 'GNU date +%s%N fallback' "$TMP/forced-date-profile.txt" || fail 'forced GNU date fallback was not selected'
grep -q 'Internal stage breakdown omitted' "$TMP/forced-date-profile.txt" || fail 'fallback profile did not omit distorted internal stage timings'
grep -q 'Diagnostic clock launches (excluded from collector totals):' "$TMP/forced-date-profile.txt" || fail 'fallback date clock launch count missing'
[[ "$(cat "$NMCLI_XDG_LOG")" == "$ORIGINAL_XDG_RUNTIME_DIR" ]] || fail 'profiler changed XDG_RUNTIME_DIR and could break session D-Bus access'

printf 'System monitor Network Stat/Networks profiling opt-in, fallback clock, D-Bus environment preservation and payload equivalence: OK\n'
