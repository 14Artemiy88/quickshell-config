#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/scripts/system_monitor.d/network_connections.sh"
fail() { printf 'System monitor network connections single-file cache: FAIL: %s\n' "$1" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin"
REAL_JQ="$(command -v jq)"
REAL_FLOCK="$(command -v flock)"
REAL_MKTEMP="$(command -v mktemp)"
REAL_MV="$(command -v mv)"
: > "$TMP/process.log"
export PROCESS_LOG="$TMP/process.log" REAL_JQ REAL_FLOCK REAL_MKTEMP REAL_MV

for spec in "jq:$REAL_JQ" "flock:$REAL_FLOCK" "mktemp:$REAL_MKTEMP" "mv:$REAL_MV"; do
    name="${spec%%:*}"; real="${spec#*:}"
    cat > "$TMP/bin/$name" <<WRAPPER
#!/usr/bin/env bash
printf '%s\\n' '$name' >> "\$PROCESS_LOG"
exec '$real' "\$@"
WRAPPER
    chmod +x "$TMP/bin/$name"
done
cat > "$TMP/bin/nmcli" <<'NMCLI'
#!/usr/bin/env bash
printf 'nmcli\n' >> "$PROCESS_LOG"
printf '%s\n' 'Home WiFi:wifi:wlan0' 'Work VPN:wireguard:'
NMCLI
chmod +x "$TMP/bin/nmcli"
PATH="$TMP/bin:$PATH"
export PATH

cache="$TMP/cache.json"
cache_time="$TMP/cache-time"
unset NETWORK_CONNECTIONS_SINGLE_FILE_CACHE
now="${EPOCHSECONDS:-0}"
[[ "$now" =~ ^[0-9]+$ ]] || fail 'Bash EPOCHSECONDS is unavailable'

# The production default (without an environment override) must publish
# timestamp and JSON together using one temp file and one atomic rename.
# The legacy companion timestamp is deliberately not created.
first="$(get_network_connections "$cache" "$cache_time")"
[[ "$(jq -cS . <<< "$first")" == "$(jq -cS . <<<'[{"name":"Home WiFi","type":"󰖩","kind":"wifi","status":"on","device":"wlan0"},{"name":"Work VPN","type":"󰠥","kind":"wireguard","status":"off","device":""}]')" ]] \
    || fail "unexpected first result: $first"
[[ -s "$cache" ]] || fail 'single-file cache was not written'
[[ ! -e "$cache_time" ]] || fail 'single-file mode unexpectedly wrote the legacy timestamp companion'
IFS= read -r record < "$cache" || fail 'single-file cache record is empty'
[[ "$record" == $'v1\t'*$'\t'* ]] || fail "unexpected cache envelope: $record"
[[ "${record#v1$'\t'}" =~ ^[0-9]+$'\t' ]] || fail 'cache envelope timestamp is not numeric'
[[ "${record#*$'\t'*$'\t'}" == "$first" ]] || fail 'cache envelope payload differs from returned JSON'
[[ "$(grep -c '^mktemp$' "$PROCESS_LOG" || true)" == 0 ]] || fail 'default locked single-file miss should avoid random mktemp'
[[ "$(grep -c '^mv$' "$PROCESS_LOG" || true)" == 1 ]] || fail 'single-file miss should perform one atomic rename'

# A fresh envelope is a process-free fast-path hit: no flock, nmcli, jq, mktemp
# or mv should be needed to read the timestamp and JSON payload.
: > "$PROCESS_LOG"
second="$(get_network_connections "$cache" "$cache_time")"
[[ "$second" == "$first" ]] || fail 'single-file fast hit changed the payload'
[[ ! -s "$PROCESS_LOG" ]] || fail "single-file fast hit launched commands: $(tr '\n' ' ' < "$PROCESS_LOG")"

# Legacy split caches remain readable during upgrade, even when the new write
# mode is enabled. The reader must not try to parse the plain JSON as an envelope.
legacy_cache="$TMP/legacy.json"
legacy_time="$TMP/legacy-time"
legacy_payload='[{"name":"Legacy","type":"󰖩","kind":"wifi","status":"on","device":"wlan0"}]'
printf '%s\n' "$legacy_payload" > "$legacy_cache"
printf '%s\n' "$now" > "$legacy_time"
legacy_result="$(get_network_connections "$legacy_cache" "$legacy_time")"
[[ "$legacy_result" == "$legacy_payload" ]] || fail 'legacy split-cache payload was not preserved'

# An expired legacy cache refreshes and upgrades to the new envelope.
stale_time=$((now - 10))
printf '%s\n' "$stale_time" > "$legacy_time"
: > "$PROCESS_LOG"
upgraded="$(get_network_connections "$legacy_cache" "$legacy_time")"
[[ "$upgraded" == "$first" ]] || fail 'expired legacy cache did not refresh into the new payload'
IFS= read -r record < "$legacy_cache" || fail 'upgraded cache is empty'
[[ "$record" == $'v1\t'*$'\t'* ]] || fail 'legacy cache was not upgraded to the versioned envelope'
[[ ! -e "$legacy_time" ]] || fail 'legacy timestamp companion remained beside the new envelope'

# Explicit zero selects the legacy split writer for rollback/diagnosis.
export NETWORK_CONNECTIONS_SINGLE_FILE_CACHE=0
legacy_writer_cache="$TMP/legacy-writer.json"
legacy_writer_time="$TMP/legacy-writer-time"
get_network_connections "$legacy_writer_cache" "$legacy_writer_time" >/dev/null
[[ -f "$legacy_writer_cache" && -f "$legacy_writer_time" ]] || fail 'legacy writer fallback stopped publishing the split cache'
IFS= read -r record < "$legacy_writer_cache" || true
[[ "$record" != v1$'\t'* ]] || fail 'legacy writer unexpectedly wrote the envelope format'

# If the envelope temp file cannot be created, the collector falls back to
# the legacy atomic pair rather than returning an uncached result or exposing
# a partially written cache. Exercise the explicit random-mktemp writer and
# make only its first mktemp call fail.
export REAL_MKTEMP
cat > "$TMP/bin/mktemp" <<'MKTEMP_FAIL_ONCE'
#!/usr/bin/env bash
count=0
[[ -f "$MKTEMP_FAIL_MARKER" ]] && read -r count < "$MKTEMP_FAIL_MARKER" || true
count=$((count + 1))
printf '%s\n' "$count" > "$MKTEMP_FAIL_MARKER"
if (( count == 1 )); then exit 1; fi
exec "$REAL_MKTEMP" "$@"
MKTEMP_FAIL_ONCE
chmod +x "$TMP/bin/mktemp"
export MKTEMP_FAIL_MARKER="$TMP/mktemp-fail-count"
export NETWORK_CONNECTIONS_SINGLE_FILE_CACHE=1
export NETWORK_CONNECTIONS_CACHE_TEMP_MODE=mktemp
fallback_cache="$TMP/fallback.json"
fallback_time="$TMP/fallback-time"
fallback_result="$(get_network_connections "$fallback_cache" "$fallback_time")"
[[ "$fallback_result" == "$first" ]] || fail 'failed envelope publication changed returned output'
[[ -f "$fallback_cache" && -f "$fallback_time" ]] || fail 'failed envelope publication did not use legacy atomic fallback'
IFS= read -r record < "$fallback_cache" || true
[[ "$record" != v1$'\t'* ]] || fail 'failed envelope publication left a malformed envelope instead of legacy JSON'

printf 'System monitor Networks default single-file cache envelope, fast hit, legacy read, opt-out and fallback: OK\n'
