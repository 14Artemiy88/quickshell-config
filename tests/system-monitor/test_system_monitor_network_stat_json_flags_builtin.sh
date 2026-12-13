#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "$0")/../.." && pwd)"
source "$ROOT/scripts/system_monitor.d/common.sh"
source "$ROOT/scripts/system_monitor.d/network_stat.sh"
fail() { printf 'System Monitor Network Stat JSON boolean flags: FAIL: %s\n' "$*" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
SYSFS="$TMP/sys-class-net"
DEV="$TMP/net-dev"
UPTIME="$TMP/uptime"
STATE="$TMP/rate-state"
TOTALS="$TMP/totals"
BOOT="$TMP/boot-id"
mkdir -p "$SYSFS/eth0/device"
printf '2\n' > "$SYSFS/eth0/ifindex"
printf '2\n' > "$SYSFS/eth0/iflink"
printf '11111111-1111-4111-8111-111111111111\n' > "$BOOT"

write_dev() {
    local rx="$1" tx="$2" include_eth="${3:-1}"
    {
        printf 'Inter-|   Receive                                                |  Transmit\n'
        printf ' face |bytes    packets errs drop fifo frame compressed multicast|bytes    packets errs drop fifo colls carrier compressed\n'
        printf ' lo: 0 1 0 0 0 0 0 0 0 1 0 0 0 0 0 0\n'
        if [[ "$include_eth" == 1 ]]; then
            printf ' eth0: %s 1 0 0 0 0 0 0 %s 1 0 0 0 0 0 0\n' "$rx" "$tx"
        fi
    } > "$DEV"
}

assert_flags() {
    local json="$1" sample="$2" speed="$3" label="$4"
    jq -e --argjson sample "$sample" --argjson speed "$speed" \
        '.sample_ready == $sample and .speed_ready == $speed and
         (.sample_ready | type) == "boolean" and (.speed_ready | type) == "boolean"' \
        <<< "$json" >/dev/null || fail "$label: incorrect JSON boolean flags: $json"
}

# The first valid sample has counters but no previous rate baseline.
printf '10.00 10.00\n' > "$UPTIME"
write_dev 1000 2000
first="$(get_network_stat "$STATE" "$DEV" "$UPTIME" "$SYSFS" "$TOTALS" "$BOOT")"
assert_flags "$first" true false 'first sample'

# A second sample on the same interface has a usable elapsed-time delta.
printf '12.00 12.00\n' > "$UPTIME"
write_dev 3000 4000
second="$(get_network_stat "$STATE" "$DEV" "$UPTIME" "$SYSFS" "$TOTALS" "$BOOT")"
assert_flags "$second" true true 'second sample'
jq -e '.speed_down == "1.00 KB/s" and .speed_up == "1.00 KB/s"' <<< "$second" >/dev/null \
    || fail "rate values changed while formatting JSON flags: $second"

# No selected interface must produce actual false booleans, not quoted strings.
printf '14.00 14.00\n' > "$UPTIME"
write_dev 0 0 0
empty="$(get_network_stat "$STATE" "$DEV" "$UPTIME" "$SYSFS" "$TOTALS" "$BOOT")"
assert_flags "$empty" false false 'empty interface sample'

# Guard against reintroducing the two command substitutions that previously
# spawned a child Bash only to render literal JSON true/false values.
if grep -Fq '"$([[ $sample_ready' "$ROOT/scripts/system_monitor.d/network_stat.sh" || \
   grep -Fq '"$([[ $speed_ready' "$ROOT/scripts/system_monitor.d/network_stat.sh"; then
    fail 'JSON boolean formatting still uses command substitutions'
fi

echo 'System Monitor Network Stat JSON boolean flags: OK'
