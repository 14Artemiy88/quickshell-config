#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/scripts/system_monitor.d/common.sh"
source "$ROOT/scripts/system_monitor.d/network_stat.sh"
fail() { printf 'System monitor Network Stat totals temp reuse: FAIL: %s\n' "$1" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
SYSFS="$TMP/sysfs"
DEV="$TMP/net-dev"
UPTIME="$TMP/uptime"
BOOT="$TMP/boot-id"
PROFILE="$TMP/profile.tsv"
mkdir -p "$SYSFS/eth0/device"
printf '2\n' > "$SYSFS/eth0/ifindex"
printf '2\n' > "$SYSFS/eth0/iflink"
printf '01234567-89ab-cdef-0123-456789abcdef\n' > "$BOOT"
printf '100.00 100.00\n' > "$UPTIME"
write_dev() {
    local rx="$1" tx="$2"
    cat > "$DEV" <<EOF_DEV
Inter-|   Receive                                                |  Transmit
 face |bytes    packets errs drop fifo frame compressed multicast|bytes    packets errs drop fifo colls carrier compressed
 lo: 0 1 0 0 0 0 0 0 0 1 0 0 0 0 0 0
 eth0: $rx 1 0 0 0 0 0 0 $tx 1 0 0 0 0 0 0
EOF_DEV
}

# A locked public call can reuse its private, deterministic sibling temp file
# while retaining the atomic rename of the durable totals file.
LOCKED_STATE="$TMP/locked-state"
LOCKED_TOTALS="$TMP/locked-totals"
write_dev 1000 2000
NETWORK_STAT_TOTALS_TEMP_MODE=mktemp get_network_stat "$LOCKED_STATE" "$DEV" "$UPTIME" "$SYSFS" "$LOCKED_TOTALS" "$BOOT" 0 >/dev/null
write_dev 1100 2200
: > "$PROFILE"
unset NETWORK_STAT_TOTALS_TEMP_MODE || true
NETWORK_COLLECTOR_PROFILE_FILE="$PROFILE" NETWORK_COLLECTOR_PROFILE_RUN_ID=default \
NETWORK_COLLECTOR_PROFILE_KIND=network_stat \
    get_network_stat "$LOCKED_STATE" "$DEV" "$UPTIME" "$SYSFS" "$LOCKED_TOTALS" "$BOOT" 0 >/dev/null

grep -Fqx $'default\tnetwork_stat\tnetwork_stat_totals_reuse_temp\t1' "$PROFILE" \
    || fail 'default locked mode did not select its deterministic temp path'
if grep -Fq $'default\tnetwork_stat\texec_mktemp_totals\t' "$PROFILE"; then
    fail 'default locked mode unexpectedly launched mktemp'
fi
grep -Fqx $'default\tnetwork_stat\texec_mv_totals\t1' "$PROFILE" \
    || fail 'default locked mode did not preserve atomic rename'
[[ ! -e "${LOCKED_TOTALS}.tmp-reuse-v1" ]] || fail 'successful atomic rename left its temp path behind'
[[ "$(stat -c %a "$LOCKED_TOTALS")" == 600 ]] || fail 'reused temp produced non-private durable totals'
grep -Fq 'v2 1100 2200 ' "$LOCKED_TOTALS" || fail 'reused temp published unexpected cumulative totals'

# The legacy random-temp writer remains an explicit rollback option.
write_dev 1200 2400
: > "$PROFILE"
NETWORK_COLLECTOR_PROFILE_FILE="$PROFILE" NETWORK_COLLECTOR_PROFILE_RUN_ID=legacy \
NETWORK_COLLECTOR_PROFILE_KIND=network_stat NETWORK_STAT_TOTALS_TEMP_MODE=mktemp \
    get_network_stat "$LOCKED_STATE" "$DEV" "$UPTIME" "$SYSFS" "$LOCKED_TOTALS" "$BOOT" 0 >/dev/null
grep -Fqx $'legacy\tnetwork_stat\texec_mktemp_totals\t1' "$PROFILE" \
    || fail 'explicit mktemp rollback did not use random tempfile'
if grep -Fq $'legacy\tnetwork_stat\tnetwork_stat_totals_reuse_temp\t' "$PROFILE"; then
    fail 'explicit mktemp rollback unexpectedly used reusable temp'
fi
grep -Fq 'v2 1200 2400 ' "$LOCKED_TOTALS" || fail 'explicit mktemp rollback published unexpected totals'

# An unlocked direct helper call must not reuse the deterministic path: it has
# no inter-process lock protecting the pathname and keeps the random mktemp.
UNLOCKED_STATE="$TMP/unlocked-state"
UNLOCKED_TOTALS="$TMP/unlocked-totals"
write_dev 1000 2000
_get_network_stat_unlocked "$UNLOCKED_STATE" "$DEV" "$UPTIME" "$SYSFS" "$UNLOCKED_TOTALS" "$BOOT" 0 0 >/dev/null
write_dev 1100 2200
: > "$PROFILE"
unset NETWORK_STAT_TOTALS_TEMP_MODE || true
NETWORK_COLLECTOR_PROFILE_FILE="$PROFILE" NETWORK_COLLECTOR_PROFILE_RUN_ID=unlocked \
NETWORK_COLLECTOR_PROFILE_KIND=network_stat \
    _get_network_stat_unlocked "$UNLOCKED_STATE" "$DEV" "$UPTIME" "$SYSFS" "$UNLOCKED_TOTALS" "$BOOT" 0 0 >/dev/null
grep -Fqx $'unlocked\tnetwork_stat\texec_mktemp_totals\t1' "$PROFILE" \
    || fail 'unlocked helper did not retain random mktemp publication'
if grep -Fq $'unlocked\tnetwork_stat\tnetwork_stat_totals_reuse_temp\t' "$PROFILE"; then
    fail 'unlocked helper incorrectly used deterministic temp path'
fi

# A symlink planted at the reusable path must not be followed or truncated.
LINK_STATE="$TMP/link-state"
LINK_TOTALS="$TMP/link-totals"
LINK_TEMP="${LINK_TOTALS}.tmp-reuse-v1"
LINK_TARGET="$TMP/link-target"
printf 'keep-me\n' > "$LINK_TARGET"
write_dev 1000 2000
NETWORK_STAT_TOTALS_TEMP_MODE=mktemp get_network_stat "$LINK_STATE" "$DEV" "$UPTIME" "$SYSFS" "$LINK_TOTALS" "$BOOT" 0 >/dev/null
ln -s "$LINK_TARGET" "$LINK_TEMP"
write_dev 1100 2200
: > "$PROFILE"
unset NETWORK_STAT_TOTALS_TEMP_MODE || true
NETWORK_COLLECTOR_PROFILE_FILE="$PROFILE" NETWORK_COLLECTOR_PROFILE_RUN_ID=symlink \
NETWORK_COLLECTOR_PROFILE_KIND=network_stat \
    get_network_stat "$LINK_STATE" "$DEV" "$UPTIME" "$SYSFS" "$LINK_TOTALS" "$BOOT" 0 >/dev/null
grep -Fqx 'keep-me' "$LINK_TARGET" || fail 'reusable path followed a planted symlink'
[[ -L "$LINK_TEMP" ]] || fail 'fallback unexpectedly removed the planted symlink'
grep -Fqx $'symlink\tnetwork_stat\texec_mktemp_totals\t1' "$PROFILE" \
    || fail 'symlink collision did not fall back to random mktemp'
[[ -f "$LINK_TOTALS" ]] || fail 'symlink fallback did not publish durable totals'

echo 'System monitor Network Stat default reusable temp, mktemp rollback, lock gating, symlink safety and atomic publication: OK'
