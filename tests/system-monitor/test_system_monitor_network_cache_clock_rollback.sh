#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/scripts/system_monitor.d/network_connections.sh"
fail() { printf 'Network connections clock rollback: FAIL: %s\n' "$1" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin"
CALLS="$TMP/nmcli-calls"
: > "$CALLS"
REAL_FLOCK="$(command -v flock)"
cat > "$TMP/bin/nmcli" <<'MOCK_NMCLI'
#!/usr/bin/env bash
count="$(( $(wc -l < "$NMCLI_CALLS") + 1 ))"
printf '%s\n' "$count" >> "$NMCLI_CALLS"
printf 'Recovered %s:wifi:wlan0\n' "$count"
MOCK_NMCLI
chmod +x "$TMP/bin/nmcli"
export NMCLI_CALLS="$CALLS"
export PATH="$TMP/bin:$PATH"

# A cache timestamp in the future must be considered expired when the wall
# clock moves backwards. Otherwise `now - cached_at < TTL` stays true for an
# arbitrarily long period and stale connection state survives the correction.
unset EPOCHSECONDS
EPOCHSECONDS=1000
export EPOCHSECONDS
CACHE="$TMP/cache.json"
CACHE_TIME="$TMP/cache-time"
printf '%s\n' '[{"name":"stale-fast","type":"wifi","kind":"wifi","status":"on","device":"wlan0"}]' > "$CACHE"
printf '1050\n' > "$CACHE_TIME"
result="$(get_network_connections "$CACHE" "$CACHE_TIME")"
[[ "$result" == '[{"name":"Recovered 1","type":"󰖩","kind":"wifi","status":"on","device":"wlan0"}]' ]] \
    || fail "fast path accepted a future timestamp instead of refreshing: $result"
[[ "$(wc -l < "$CALLS")" -eq 1 ]] || fail 'fast path did not trigger exactly one refresh'
_network_connections_read_cache "$CACHE" "$CACHE_TIME" || fail 'fast path refresh did not publish a readable cache'
[[ "$NETWORK_CONNECTIONS_CACHED_AT" == 1000 ]] || fail 'fast path refresh did not replace the future timestamp'

# Exercise the locked recheck separately: the cache timestamp is absent when
# the fast path is evaluated, then appears in the future while flock is being
# acquired. The helper must reject it and perform one fresh nmcli request.
LOCK_CACHE="$TMP/locked-cache.json"
LOCK_TIME="$TMP/locked-cache-time"
printf '%s\n' '[{"name":"stale-locked","type":"wifi","kind":"wifi","status":"on","device":"wlan0"}]' > "$LOCK_CACHE"
rm -f -- "$LOCK_TIME"
cat > "$TMP/bin/flock" <<'MOCK_FLOCK'
#!/usr/bin/env bash
printf '1050\n' > "$LOCK_CACHE_TIME"
exec "$REAL_FLOCK" "$@"
MOCK_FLOCK
chmod +x "$TMP/bin/flock"
export LOCK_CACHE_TIME="$LOCK_TIME" REAL_FLOCK
result="$(get_network_connections "$LOCK_CACHE" "$LOCK_TIME")"
[[ "$result" == '[{"name":"Recovered 2","type":"󰖩","kind":"wifi","status":"on","device":"wlan0"}]' ]] \
    || fail "locked recheck accepted a future timestamp instead of refreshing: $result"
[[ "$(wc -l < "$CALLS")" -eq 2 ]] || fail 'locked recheck did not trigger exactly one additional refresh'
_network_connections_read_cache "$LOCK_CACHE" "$LOCK_TIME" || fail 'locked refresh did not publish a readable cache'
[[ "$NETWORK_CONNECTIONS_CACHED_AT" == 1000 ]] || fail 'locked refresh did not replace the future timestamp'

printf 'Network connections clock rollback: fast cache and locked recheck both expire future timestamps: OK\n'
