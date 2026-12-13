#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/scripts/system_monitor.d/common.sh"
source "$ROOT/scripts/system_monitor.d/network_stat.sh"
fail() { echo "System monitor network totals persistence: FAIL: $*" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
RUNTIME_STATE="$TMP/runtime/net-rate"
TOTALS_STATE="$TMP/state/network-stat-totals-persistent-v1"
DEV="$TMP/net-dev"
UPTIME="$TMP/uptime"
BOOT_ID="$TMP/boot-id"
SYSFS="$TMP/sys-class-net"
mkdir -p "$TMP/state" "$TMP/runtime" "$SYSFS/eth0/device" "$SYSFS/wlan0/device"
printf '11111111-1111-4111-8111-111111111111\n' > "$BOOT_ID"
printf '2\n' > "$SYSFS/eth0/ifindex"
printf '2\n' > "$SYSFS/eth0/iflink"
printf '3\n' > "$SYSFS/wlan0/ifindex"
printf '3\n' > "$SYSFS/wlan0/iflink"

write_dev() {
    local eth_rx="${1:-0}" eth_tx="${2:-0}" wlan_rx="${3:-0}" wlan_tx="${4:-0}" include_eth="${5:-1}" include_wlan="${6:-1}"
    {
        printf 'Inter-|   Receive                                                |  Transmit\n'
        printf ' face |bytes    packets errs drop fifo frame compressed multicast|bytes    packets errs drop fifo colls carrier compressed\n'
        printf ' lo: 0 1 0 0 0 0 0 0 0 1 0 0 0 0 0 0\n'
        if [[ "$include_eth" == 1 ]]; then
            printf ' eth0: %s 1 0 0 0 0 0 0 %s 1 0 0 0 0 0 0\n' "$eth_rx" "$eth_tx"
        fi
        if [[ "$include_wlan" == 1 ]]; then
            printf ' wlan0: %s 1 0 0 0 0 0 0 %s 1 0 0 0 0 0 0\n' "$wlan_rx" "$wlan_tx"
        fi
    } > "$DEV"
}

assert_totals() {
    local json="$1" down="$2" up="$3" label="$4"
    jq -e --arg down "$down" --arg up "$up" '.down == $down and .up == $up' <<< "$json" >/dev/null \
        || fail "$label: expected down=$down up=$up, got $json"
}

# First observation seeds the total from the kernel counters already visible.
printf '100.00 100.00\n' > "$UPTIME"
write_dev 1000 2000 0 0 1 0
actual="$(get_network_stat "$RUNTIME_STATE" "$DEV" "$UPTIME" "$SYSFS" "$TOTALS_STATE" "$BOOT_ID")"
assert_totals "$actual" '1.00 KB' '2.00 KB' 'initial interface baseline'
[[ -f "$TOTALS_STATE" ]] || fail 'persistent total state was not created'
grep -q '^v2 1000 2000 11111111-1111-4111-8111-111111111111$' "$TOTALS_STATE" || fail 'persistent state must include the boot identity and byte totals'
[[ "$(stat -c '%a' "$TOTALS_STATE")" == 600 ]] || fail 'persistent total state must be private (0600)'

# Normal traffic adds only the per-interface delta.
printf '101.00 101.00\n' > "$UPTIME"
write_dev 1500 2600 0 0 1 0
actual="$(get_network_stat "$RUNTIME_STATE" "$DEV" "$UPTIME" "$SYSFS" "$TOTALS_STATE" "$BOOT_ID")"
assert_totals "$actual" '1.50 KB' '2.60 KB' 'normal counter increment'
jq -e '.speed_down == "500 B/s" and .speed_up == "600 B/s"' <<< "$actual" >/dev/null \
    || fail "speed must remain the delta over elapsed time: $actual"

# Renaming a live interface does not create a new counter identity: Linux
# preserves its ifindex across the rename, so only post-rename deltas are added.
RENAME_TOTALS="$TMP/state/network-rename-totals"
RENAME_RUNTIME="$TMP/runtime/network-rename-rate"
cp "$TOTALS_STATE" "$RENAME_TOTALS"
mkdir -p "$SYSFS/lan0/device"
printf '2\n' > "$SYSFS/lan0/ifindex"
printf '2\n' > "$SYSFS/lan0/iflink"
printf '101.50 101.50\n' > "$UPTIME"
cat > "$DEV" <<'EOF_RENAME'
Inter-|   Receive                                                |  Transmit
 face |bytes    packets errs drop fifo frame compressed multicast|bytes    packets errs drop fifo colls carrier compressed
 lo: 0 1 0 0 0 0 0 0 0 1 0 0 0 0 0 0
 lan0: 1750 1 0 0 0 0 0 0 2900 1 0 0 0 0 0 0
EOF_RENAME
actual="$(get_network_stat "$RENAME_RUNTIME" "$DEV" "$UPTIME" "$SYSFS" "$RENAME_TOTALS" "$BOOT_ID")"
assert_totals "$actual" '1.75 KB' '2.90 KB' 'interface rename preserves cumulative counter identity'

# A second hardware interface contributes its current since-up counters once;
# the previous interface baseline is retained for when it returns.
printf '102.00 102.00\n' > "$UPTIME"
write_dev 1500 2600 10000 20000 0 1
actual="$(get_network_stat "$RUNTIME_STATE" "$DEV" "$UPTIME" "$SYSFS" "$TOTALS_STATE" "$BOOT_ID")"
assert_totals "$actual" '11.50 KB' '22.60 KB' 'new interface is added once'
jq -e '.speed_down == "0 B/s" and .speed_up == "0 B/s"' <<< "$actual" >/dev/null \
    || fail "interface-set change must reset speed baseline: $actual"

# A device counter reset (same ifindex after driver/device reinitialization)
# adds the new post-reset bytes rather than subtracting unrelated old values.
printf '103.00 103.00\n' > "$UPTIME"
write_dev 1500 2600 100 200 0 1
actual="$(get_network_stat "$RUNTIME_STATE" "$DEV" "$UPTIME" "$SYSFS" "$TOTALS_STATE" "$BOOT_ID")"
assert_totals "$actual" '11.60 KB' '22.80 KB' 'counter reset preserves prior cumulative total'
jq -e '.speed_down == "0 B/s" and .speed_up == "0 B/s"' <<< "$actual" >/dev/null \
    || fail "counter reset must not create a negative/huge rate: $actual"

# Removing an interface from the current sample does not discard its baseline.
printf '104.00 104.00\n' > "$UPTIME"
write_dev 1600 2800 0 0 1 0
actual="$(get_network_stat "$RUNTIME_STATE" "$DEV" "$UPTIME" "$SYSFS" "$TOTALS_STATE" "$BOOT_ID")"
assert_totals "$actual" '11.70 KB' '23.00 KB' 'traffic on returning Ethernet is accumulated'

# The persistent counter total survives a complete System Monitor rate-state
# reset (which is what happens when its runtime state is recreated).
rm -f "$RUNTIME_STATE"
printf '105.00 105.00\n' > "$UPTIME"
write_dev 1700 2900 0 0 1 0
actual="$(get_network_stat "$RUNTIME_STATE" "$DEV" "$UPTIME" "$SYSFS" "$TOTALS_STATE" "$BOOT_ID")"
assert_totals "$actual" '11.80 KB' '23.10 KB' 'cumulative totals survive collector restart'
jq -e '.speed_down == "0 B/s" and .speed_up == "0 B/s"' <<< "$actual" >/dev/null \
    || fail "new runtime baseline must suppress first-sample speed: $actual"

# An idle poll should not rewrite the persistent state file on every refresh.
mtime_before="$(stat -c '%Y' "$TOTALS_STATE")"
sleep 1.1
printf '106.00 106.00\n' > "$UPTIME"
actual="$(get_network_stat "$RUNTIME_STATE" "$DEV" "$UPTIME" "$SYSFS" "$TOTALS_STATE" "$BOOT_ID")"
mtime_after="$(stat -c '%Y' "$TOTALS_STATE")"
[[ "$mtime_after" == "$mtime_before" ]] || fail 'idle polls should not rewrite unchanged cumulative state'

printf '22222222-2222-4222-8222-222222222222\n' > "$BOOT_ID"
printf '107.00 107.00\n' > "$UPTIME"
write_dev 2000000 3000000 0 0 1 0
actual="$(get_network_stat "$RUNTIME_STATE" "$DEV" "$UPTIME" "$SYSFS" "$TOTALS_STATE" "$BOOT_ID")"
read -r state_version state_down state_up state_boot < "$TOTALS_STATE"
[[ "$state_version" == v2 && "$state_down" == 2000000 && "$state_up" == 3000000 && "$state_boot" == 22222222-2222-4222-8222-222222222222 ]] \
    || fail "default session mode must reset totals after a boot change: $(head -n 1 "$TOTALS_STATE")"
jq -e '.speed_down == "0 B/s" and .speed_up == "0 B/s"' <<< "$actual" >/dev/null \
    || fail "new boot must reset the monotonic rate baseline even when uptime increased: $actual"

# Explicit opt-in keeps the cumulative total across a system reboot.
PERSIST_TOTALS="$TMP/state/network-stat-persistent-totals"
PERSIST_RUNTIME="$TMP/runtime/network-persist-rate"
printf '11111111-1111-4111-8111-111111111111\n' > "$BOOT_ID"
printf '100.00 100.00\n' > "$UPTIME"
write_dev 1000 2000 0 0 1 0
get_network_stat "$PERSIST_RUNTIME" "$DEV" "$UPTIME" "$SYSFS" "$PERSIST_TOTALS" "$BOOT_ID" 1 >/dev/null
printf '22222222-2222-4222-8222-222222222222\n' > "$BOOT_ID"
printf '107.00 107.00\n' > "$UPTIME"
write_dev 2000000 3000000 0 0 1 0
actual="$(get_network_stat "$PERSIST_RUNTIME" "$DEV" "$UPTIME" "$SYSFS" "$PERSIST_TOTALS" "$BOOT_ID" 1)"
read -r state_version state_down state_up state_boot < "$PERSIST_TOTALS"
[[ "$state_version" == v2 && "$state_down" == 2001000 && "$state_up" == 3002000 && "$state_boot" == 22222222-2222-4222-8222-222222222222 ]] \
    || fail "opt-in persistence must retain the old total and add the new boot counters: $(head -n 1 "$PERSIST_TOTALS")"
jq -e '.speed_down == "0 B/s" and .speed_up == "0 B/s"' <<< "$actual" >/dev/null \
    || fail "persistent mode must still reset the monotonic rate baseline at boot: $actual"

# The System Monitor state selector stores session-only totals in runtime and
# copies them to persistent storage only on explicit opt-in. Disabling removes
# the runtime checkpoint so the next sample starts a fresh session baseline.
SELECT_SESSION="$TMP/runtime/network-select-session"
SELECT_PERSIST="$TMP/state/network-select-persistent"
SELECT_MODE="$TMP/runtime/network-select-mode"
printf 'v2 1500 2600 11111111-1111-4111-8111-111111111111\niface eth0 2 1500 2600\n' > "$SELECT_SESSION"
network_stat_select_totals_file "$SELECT_SESSION" "$SELECT_PERSIST" "$SELECT_MODE" 0 "$BOOT_ID"
[[ "$NETWORK_STAT_TOTALS_PATH" == "$SELECT_SESSION" && ! -e "$SELECT_PERSIST" ]] || fail 'default mode must use runtime-only session state'
printf '11111111-1111-4111-8111-111111111111\n' > "$BOOT_ID"
network_stat_select_totals_file "$SELECT_SESSION" "$SELECT_PERSIST" "$SELECT_MODE" 1 "$BOOT_ID"
[[ "$NETWORK_STAT_TOTALS_PATH" == "$SELECT_PERSIST" && -f "$SELECT_PERSIST" ]] || fail 'enabling persistence must migrate current session totals into state storage'
cmp -s "$SELECT_SESSION" "$SELECT_PERSIST" || fail 'opt-in migration must preserve the current session baseline'
network_stat_select_totals_file "$SELECT_SESSION" "$SELECT_PERSIST" "$SELECT_MODE" 0 "$BOOT_ID"
[[ "$NETWORK_STAT_TOTALS_PATH" == "$SELECT_SESSION" && ! -e "$SELECT_SESSION" ]] || fail 'disabling persistence must discard the old runtime session checkpoint'

# The UI labels network byte counts and rates using decimal units and
# documents interface-level totals separately from application/session counters.
for unit in KB MB GB TB; do
    grep -Fq "unit=$unit" "$ROOT/scripts/system_monitor.d/common.sh" || fail "missing decimal unit label $unit"
done
grep -Fq 'не обязан совпадать со статистикой сеанса отдельной программы' \
    "$ROOT/components/settings/sections/SettingsNetworkSection.qml" \
    || fail 'network settings must explain interface totals vs application-session stats'
grep -Fq 'network-stat-totals-persistent-v1' "$ROOT/scripts/system_monitor" \
    || fail 'System Monitor must retain a dedicated opt-in persistent state path'
grep -Fq 'totals-session-v1' "$ROOT/scripts/system_monitor" \
    || fail 'System Monitor must use a runtime-only state path by default'
grep -Fq 'network_stat_select_totals_file' "$ROOT/scripts/system_monitor" \
    || fail 'System Monitor must select the state path using the persistence setting'

printf 'System Monitor network cumulative totals, per-interface reset handling, restart persistence and decimal units: OK\n'
