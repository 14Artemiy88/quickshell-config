#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/scripts/system_monitor.d/network_connections.sh"
fail() { printf 'Network connections TTL boundary: FAIL: %s\n' "$1" >&2; exit 1; }

command -v jq >/dev/null 2>&1 || fail 'jq is unavailable'
command -v timeout >/dev/null 2>&1 || fail 'GNU timeout is unavailable'
network_connections_set_cache_ttl_for_interval 200
[[ "$NETWORK_CONNECTIONS_CACHE_TTL_SECONDS" == 2 ]] || fail '200ms interval should use 2s cache TTL'
network_connections_set_cache_ttl_for_interval 2000
[[ "$NETWORK_CONNECTIONS_CACHE_TTL_SECONDS" == 3 ]] || fail '2000ms interval should use 3s cache TTL'
network_connections_set_cache_ttl_for_interval 10000
[[ "$NETWORK_CONNECTIONS_CACHE_TTL_SECONDS" == 5 ]] || fail '10000ms interval should cap cache TTL at 5s'
NETWORK_CONNECTIONS_CACHE_TTL_SECONDS=2

TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin"
CALL_LOG="$TMP/nmcli.log"
: > "$CALL_LOG"
cat > "$TMP/bin/nmcli" <<'MOCK'
#!/usr/bin/env bash
printf 'call\n' >> "$NMCLI_CALL_LOG"
printf 'Office:wifi:wlan0\n'
MOCK
chmod +x "$TMP/bin/nmcli"
export NMCLI_CALL_LOG="$CALL_LOG"
export PATH="$TMP/bin:$PATH"

# EPOCHSECONDS is unset before assigning so the test can advance the shell's
# cached integer clock deterministically across the strict 2-second boundary.
unset EPOCHSECONDS
EPOCHSECONDS=1000
export EPOCHSECONDS
cache="$TMP/cache.json"
cache_time="$TMP/cache-time"
profile="$TMP/profile.tsv"
export NETWORK_COLLECTOR_PROFILE_FILE="$profile"
export NETWORK_COLLECTOR_PROFILE_RUN_ID=ttl-boundary
export NETWORK_COLLECTOR_PROFILE_KIND=connections_ttl_boundary

first="$(get_network_connections "$cache" "$cache_time")"
[[ "$first" == '[{"name":"Office","type":"󰖩","kind":"wifi","status":"on","device":"wlan0"}]' ]] \
    || fail "first refresh returned unexpected JSON: $first"
[[ "$(wc -l < "$CALL_LOG")" -eq 1 ]] || fail 'cold cache did not call nmcli once'

EPOCHSECONDS=1001
second="$(get_network_connections "$cache" "$cache_time")"
[[ "$second" == "$first" ]] || fail '1-second-old cache payload changed'
[[ "$(wc -l < "$CALL_LOG")" -eq 1 ]] || fail 'cache age 1s should be a fast hit, not another nmcli call'
grep -q $'^ttl-boundary\tconnections_ttl_boundary\tconnections_cache_fast_hit\t1$' "$profile" \
    || fail '1-second cache hit was not recorded'

EPOCHSECONDS=1002
third="$(get_network_connections "$cache" "$cache_time")"
[[ "$third" == "$first" ]] || fail 'refresh at exact TTL boundary changed the payload'
[[ "$(wc -l < "$CALL_LOG")" -eq 2 ]] || fail 'cache age exactly 2s must expire and refresh once'
_network_connections_read_cache "$cache" "$cache_time" || fail 'refreshed cache could not be read'
[[ "$NETWORK_CONNECTIONS_CACHED_AT" == 1002 ]] || fail 'refreshed cache timestamp was not atomically updated'
grep -q $'^ttl-boundary\tconnections_ttl_boundary\tconnections_cache_fast_miss\t1$' "$profile" \
    || fail 'expired cache miss was not recorded'
jq -e 'type == "array" and length == 1 and .[0].name == "Office"' <<< "$NETWORK_CONNECTIONS_CACHED_PAYLOAD" >/dev/null \
    || fail 'published cache is not valid JSON'

printf 'Network connections TTL boundary: age 1s is fresh; age 2s expires and refreshes exactly once: OK\n'
