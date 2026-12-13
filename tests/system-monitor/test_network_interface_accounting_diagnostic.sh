#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT="$ROOT/scripts/diagnostics/network-interface-accounting"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail() { printf 'Network interface accounting diagnostic: FAIL: %s\n' "$*" >&2; exit 1; }

mkdir -p "$TMP/sys/eth0/device" "$TMP/sys/wlan0/device" "$TMP/sys/tun0"
printf '2\n' > "$TMP/sys/eth0/ifindex"
printf '2\n' > "$TMP/sys/eth0/iflink"
printf '3\n' > "$TMP/sys/wlan0/ifindex"
printf '3\n' > "$TMP/sys/wlan0/iflink"
printf '11\n' > "$TMP/sys/tun0/ifindex"
printf '2\n' > "$TMP/sys/tun0/iflink"
cat > "$TMP/net-dev" <<'EOF_NET'
Inter-|   Receive                                                |  Transmit
 face |bytes    packets errs drop fifo frame compressed multicast|bytes    packets errs drop fifo colls carrier compressed
  lo: 900 1 0 0 0 0 0 0 800 1 0 0 0 0 0 0
 eth0: 1000 1 0 0 0 0 0 0 2000 1 0 0 0 0 0 0
 wlan0: 3000 1 0 0 0 0 0 0 4000 1 0 0 0 0 0 0
 tun0: 5000 1 0 0 0 0 0 0 6000 1 0 0 0 0 0 0
EOF_NET
printf 'default via 192.0.2.1 dev tun0 proto static\ndefault via 192.0.2.254 dev eth0 metric 100\n' > "$TMP/routes"
output="$($SCRIPT "$TMP/net-dev" "$TMP/sys" "$TMP/routes")"
grep -Fq 'eth0' <<< "$output" || fail 'physical interface should be listed'
grep -Fq 'wlan0' <<< "$output" || fail 'all device-backed leaf interfaces should be listed'
grep -Fq 'tun0' <<< "$output" || fail 'excluded tunnel interface should still be visible in diagnostic output'
grep -Fq 'EXCLUDED' <<< "$(grep '^tun0 ' <<< "$output")" || fail 'stacked tunnel should be shown as excluded'
grep -Fq 'WARNING: default-route interface tun0 is excluded' <<< "$output" || fail 'diagnostic must identify when the default route is excluded'
grep -Fq 'Included totals: RX=4000 bytes, TX=6000 bytes' <<< "$output" || fail 'included totals must match leaf hardware interfaces'
grep -Fq 'Excluded totals: RX=5000 bytes, TX=6000 bytes' <<< "$output" || fail 'excluded totals must remain visible'

# Minimal environments without a device-backed leaf use the documented
# fallback and include every non-loopback interface.
mkdir -p "$TMP/virtual-only/tun0"
printf '11\n' > "$TMP/virtual-only/tun0/ifindex"
printf '2\n' > "$TMP/virtual-only/tun0/iflink"
output="$($SCRIPT "$TMP/net-dev" "$TMP/virtual-only" "$TMP/routes")"
grep -Fq 'Selection policy: fallback' <<< "$output" || fail 'no-device fallback must be explained'
grep -Eq '^tun0[[:space:]]+11[[:space:]]+2[[:space:]]+INCLUDED' <<< "$output" || fail 'fallback must include non-loopback virtual interfaces'

printf 'Network interface accounting diagnostic and default-route coverage: OK\n'
