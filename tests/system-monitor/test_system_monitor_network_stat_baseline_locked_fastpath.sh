#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/scripts/system_monitor.d/common.sh"
source "$ROOT/scripts/system_monitor.d/network_stat.sh"
fail() { echo "System monitor network stat locked baseline fast path: FAIL: $*" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
SYSFS="$TMP/sys-class-net"
DEV="$TMP/net-dev"
UPTIME="$TMP/uptime"
PROFILE="$TMP/profile.tsv"
mkdir -p "$SYSFS/eth0/device"
printf '2\n' > "$SYSFS/eth0/ifindex"
printf '2\n' > "$SYSFS/eth0/iflink"
cat > "$DEV" <<'EOF_DEV'
Inter-|   Receive                                                |  Transmit
 face |bytes    packets errs drop fifo frame compressed multicast|bytes    packets errs drop fifo colls carrier compressed
 lo: 0 1 0 0 0 0 0 0 0 1 0 0 0 0 0 0
 eth0: 1000 1 0 0 0 0 0 0 2000 1 0 0 0 0 0 0
EOF_DEV
printf '100.00 100.00\n' > "$UPTIME"
printf '01234567-89ab-cdef-0123-456789abcdef\n' > "$TMP/boot-id"

LOCKED_STATE="$TMP/locked-state"
LOCKED_TOTALS="$TMP/locked-totals"
# Seed cumulative totals and the rate baseline through the public locked API.
get_network_stat "$LOCKED_STATE" "$DEV" "$UPTIME" "$SYSFS" "$LOCKED_TOTALS" "$TMP/boot-id" 0 >/dev/null
[[ -f "$LOCKED_STATE.totals" || -f "$LOCKED_TOTALS" ]] || fail 'first sample did not initialize durable totals'

# With unchanged counters, the durable totals do not need publishing. The
# public wrapper holds the shared flock, so the ephemeral baseline can be
# written directly without mktemp/mv.
printf '100.25 100.25\n' > "$UPTIME"
: > "$PROFILE"
NETWORK_COLLECTOR_PROFILE_FILE="$PROFILE"
NETWORK_COLLECTOR_PROFILE_RUN_ID=locked
export NETWORK_COLLECTOR_PROFILE_FILE NETWORK_COLLECTOR_PROFILE_RUN_ID
get_network_stat "$LOCKED_STATE" "$DEV" "$UPTIME" "$SYSFS" "$LOCKED_TOTALS" "$TMP/boot-id" 0 >/dev/null
unset NETWORK_COLLECTOR_PROFILE_FILE NETWORK_COLLECTOR_PROFILE_RUN_ID

grep -Fqx $'locked\tnetwork_stat\tnetwork_stat_baseline_direct_publish\t1' "$PROFILE" \
    || fail 'locked public path did not record direct baseline publication'
if grep -Eq $'locked\tnetwork_stat\texec_(mktemp|mv|rm)\t' "$PROFILE"; then
    fail 'locked steady-state baseline unexpectedly launched a temp-file command'
fi
grep -Fqx $'locked\tnetwork_stat\texec_flock\t1' "$PROFILE" \
    || fail 'public path did not retain the state lock'
[[ "$(awk '{print NF}' "$LOCKED_STATE")" == 4 ]] || fail 'direct baseline write produced an invalid state row'
[[ "$(stat -c %a "$LOCKED_STATE")" == 600 ]] || fail "locked baseline permissions changed: $(stat -c %a "$LOCKED_STATE")"

# Direct calls to the unlocked helper keep the previous atomic replacement
# path because there is no lock contract protecting concurrent readers.
UNLOCKED_STATE="$TMP/unlocked-state"
UNLOCKED_TOTALS="$TMP/unlocked-totals"
_get_network_stat_unlocked "$UNLOCKED_STATE" "$DEV" "$UPTIME" "$SYSFS" "$UNLOCKED_TOTALS" "$TMP/boot-id" 0 >/dev/null
printf '100.50 100.50\n' > "$UPTIME"
: > "$PROFILE"
NETWORK_COLLECTOR_PROFILE_FILE="$PROFILE"
NETWORK_COLLECTOR_PROFILE_RUN_ID=unlocked
export NETWORK_COLLECTOR_PROFILE_FILE NETWORK_COLLECTOR_PROFILE_RUN_ID
_get_network_stat_unlocked "$UNLOCKED_STATE" "$DEV" "$UPTIME" "$SYSFS" "$UNLOCKED_TOTALS" "$TMP/boot-id" 0 >/dev/null
unset NETWORK_COLLECTOR_PROFILE_FILE NETWORK_COLLECTOR_PROFILE_RUN_ID

grep -Fqx $'unlocked\tnetwork_stat\texec_mktemp\t1' "$PROFILE" \
    || fail 'unlocked helper did not retain atomic temp-file publication'
grep -Fqx $'unlocked\tnetwork_stat\texec_mv\t1' "$PROFILE" \
    || fail 'unlocked helper did not retain atomic rename publication'
if grep -Fq $'unlocked\tnetwork_stat\tnetwork_stat_baseline_direct_publish\t' "$PROFILE"; then
    fail 'unlocked helper incorrectly used direct baseline publication'
fi
[[ "$(awk '{print NF}' "$UNLOCKED_STATE")" == 4 ]] || fail 'atomic fallback produced an invalid state row'

echo 'System monitor network stat locked baseline fast path: OK'
