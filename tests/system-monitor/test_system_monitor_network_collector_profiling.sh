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
grep -q $'^stat-1\tnetwork_stat\tnetwork_stat_baseline_direct_publish\t1$' "$PROFILE" || fail 'Network Stat direct baseline publish event missing'
grep -q $'^stat-1\tnetwork_stat\tnetwork_stat_totals_reuse_temp\t1$' "$PROFILE" || fail 'Network Stat default reusable totals temp event missing'
if grep -q $'^stat-1\tnetwork_stat\texec_mktemp_totals\t' "$PROFILE"; then fail 'default locked totals publication unexpectedly launched mktemp'; fi
grep -q $'^stat-1\tnetwork_stat\texec_mv_totals\t1$' "$PROFILE" || fail 'Network Stat cumulative totals atomic rename count missing'
if grep -q $'^stat-1\tnetwork_stat\texec_mktemp\t' "$PROFILE" || grep -q $'^stat-1\tnetwork_stat\texec_mv\t' "$PROFILE"; then fail 'locked baseline publication should not launch its own tempfile/rename'; fi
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
grep -q $'^miss-1\tconnections_cache_miss\texec_awk\t1$' "$PROFILE" || fail 'AWK launch count missing'
grep -q $'^miss-1\tconnections_cache_miss\tconnections_json_awk_encode\t1$' "$PROFILE" || fail 'production AWK JSON encoder event missing'
if grep -q $'^miss-1\tconnections_cache_miss\texec_jq\t' "$PROFILE"; then fail 'production AWK JSON encoder unexpectedly launched jq'; fi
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

# Exercise the /proc/uptime clock branch without requiring an older Bash.
# This fallback keeps useful internal-stage timings on Bash < 5.0 without
# spawning date from the collector hot path.
NETWORK_COLLECTOR_PROFILE_RUNS=2 NETWORK_COLLECTOR_PROFILE_WARMUPS=0 \
NETWORK_COLLECTOR_PROFILE_FORCE_UPTIME=1 \
    "$ROOT/scripts/diagnostics/profile-network-collectors" > "$TMP/forced-uptime-profile.txt"
grep -q '^Clock: /proc/uptime (monotonic, 10 ms resolution)$' "$TMP/forced-uptime-profile.txt" || fail '/proc/uptime fallback clock was not selected'
grep -q 'Internal stage timings (median / p95, ms):' "$TMP/forced-uptime-profile.txt" || fail '/proc/uptime fallback should retain internal-stage timings'
grep -Eq 'network_stat_proc_net_dev_scan_us[[:space:]]+[0-9]' "$TMP/forced-uptime-profile.txt" || fail 'Network Stat procfs stage timing missing with /proc/uptime'
grep -Eq 'network_stat_baseline_direct_publish[[:space:]]+1\.00' "$TMP/forced-uptime-profile.txt" || fail 'locked direct baseline publication count missing from profiler summary'
for metric in network_stat_signature_us network_stat_totals_read_us network_stat_totals_apply_us \
    network_stat_totals_publish_us network_stat_rate_calculation_us network_stat_byte_format_us \
    network_stat_json_output_us network_stat_baseline_publish_us; do
    grep -Eq "${metric}[[:space:]]+[0-9]" "$TMP/forced-uptime-profile.txt" || fail "Network Stat substage timing missing: $metric"
done
grep -Eq 'connections_cache_hit_total_us[[:space:]]+[0-9]' "$TMP/forced-uptime-profile.txt" || fail 'Networks cache-hit stage timing missing with /proc/uptime'
grep -Eq 'connections_cache_fast_hit[[:space:]]+1\.00' "$TMP/forced-uptime-profile.txt" || fail '/proc/uptime profile cache-hit scenario did not produce a real hit'

# Exercise the GNU date whole-call fallback explicitly. Internal timings stay
# omitted here because spawning date in the collector hot path would distort it.
NETWORK_COLLECTOR_PROFILE_RUNS=1 NETWORK_COLLECTOR_PROFILE_WARMUPS=0 \
NETWORK_COLLECTOR_PROFILE_FORCE_DATE=1 \
    "$ROOT/scripts/diagnostics/profile-network-collectors" > "$TMP/forced-date-profile.txt"
grep -q 'GNU date +%s%N fallback' "$TMP/forced-date-profile.txt" || fail 'forced GNU date fallback was not selected'
grep -q 'Internal stage breakdown omitted' "$TMP/forced-date-profile.txt" || fail 'fallback profile did not omit distorted internal stage timings'
grep -q 'Diagnostic clock launches (excluded from collector totals):' "$TMP/forced-date-profile.txt" || fail 'fallback date clock launch count missing'
grep -Eq 'connections_cache_fast_hit[[:space:]]+1\.00' "$TMP/forced-date-profile.txt" || fail 'profiler cache-hit scenario did not produce a real fast cache hit'
# The hit path must avoid all refresh/locking tools; only the miss scenario
# should launch nmcli, awk, the selected JSON encoder and cache-publish helpers. Parse only
# the launch-breakdown subsection for cache hits, not the later counter table.
if awk '
    /Collector events and process launches/ { in_launch = 1; next }
    /Cache and scan counters/ { in_launch = 0 }
    in_launch && /^  connections_cache_hit:/ { in_hit = 1; next }
    in_launch && in_hit && /^  / { in_hit = 0 }
    in_launch && in_hit && /^[[:space:]]+(flock|timeout|nmcli|awk|jq|mktemp|mv|rm)[[:space:]]/ { found = 1 }
    END { exit !found }
' "$TMP/forced-date-profile.txt"; then
    fail 'profiled cache-hit path launched a refresh helper'
fi
[[ "$(cat "$NMCLI_XDG_LOG")" == "$ORIGINAL_XDG_RUNTIME_DIR" ]] || fail 'profiler changed XDG_RUNTIME_DIR and could break session D-Bus access'

printf 'System monitor Network Stat/Networks profiling opt-in, fallback clock, D-Bus environment preservation and payload equivalence: OK\n'
