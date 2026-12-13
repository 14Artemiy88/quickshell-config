#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/scripts/system_monitor.d/network_connections.sh"
fail() { printf 'System monitor Networks PID temp fast path: FAIL: %s\n' "$1" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin"
REAL_FLOCK="$(command -v flock)"
REAL_MKTEMP="$(command -v mktemp)"
REAL_MV="$(command -v mv)"
PROCESS_LOG="$TMP/process.log"
PROFILE_FILE="$TMP/profile.tsv"
: > "$PROCESS_LOG"
: > "$PROFILE_FILE"
export REAL_FLOCK REAL_MKTEMP REAL_MV PROCESS_LOG PROFILE_FILE

for tool in flock mktemp mv; do
    real_var="REAL_${tool^^}"
    real_path="${!real_var}"
    cat > "$TMP/bin/$tool" <<WRAPPER
#!/usr/bin/env bash
printf '%s\\n' '$tool' >> "\$PROCESS_LOG"
exec '$real_path' "\$@"
WRAPPER
    chmod +x "$TMP/bin/$tool"
done
cat > "$TMP/bin/nmcli" <<'NMCLI'
#!/usr/bin/env bash
printf '%s\n' 'Home WiFi:wifi:wlan0' 'Work VPN:wireguard:'
NMCLI
chmod +x "$TMP/bin/nmcli"
PATH="$TMP/bin:$PATH"
export PATH

# The temp creator must use exclusive creation, preserve the caller's umask
# and noclobber setting, and never truncate an existing file or symlink.
target="$TMP/symlink-target"
printf 'keep-me\n' > "$target"
symlink_candidate="$TMP/symlink-candidate"
ln -s "$target" "$symlink_candidate"
old_umask="$(umask)"
old_noclobber=0
[[ "$-" == *C* ]] && old_noclobber=1
created_path=''
if _network_connections_create_pid_temp created_path "$symlink_candidate"; then
    fail 'PID temp helper accepted a symlink candidate'
fi
[[ -L "$symlink_candidate" ]] || fail 'symlink candidate was changed'
[[ "$(cat "$target")" == keep-me ]] || fail 'symlink target was truncated'
[[ "$(umask)" == "$old_umask" ]] || fail 'PID temp helper did not restore umask'
if (( old_noclobber )); then [[ "$-" == *C* ]] || fail 'PID temp helper cleared caller noclobber';
else [[ "$-" != *C* ]] || fail 'PID temp helper enabled caller noclobber'; fi

existing_candidate="$TMP/existing-candidate"
printf 'keep-existing\n' > "$existing_candidate"
if _network_connections_create_pid_temp created_path "$existing_candidate"; then
    fail 'PID temp helper accepted an existing regular file'
fi
[[ "$(cat "$existing_candidate")" == keep-existing ]] || fail 'existing candidate was truncated'

fresh_candidate="$TMP/fresh-candidate"
_network_connections_create_pid_temp created_path "$fresh_candidate" || fail 'PID temp helper could not create a fresh candidate'
[[ "$created_path" == "$fresh_candidate" && -f "$fresh_candidate" && ! -L "$fresh_candidate" ]] || fail 'fresh temp path was not returned as a regular file'
[[ "$(stat -c '%a' "$fresh_candidate")" == 600 ]] || fail 'fresh PID temp does not have mode 0600'
rm -f -- "$fresh_candidate"

# The locked production refresh defaults to a PID-qualified O_EXCL temp
# and still publishes the envelope through one atomic mv without mktemp.
cache="$TMP/locked-cache.json"
cache_time="$TMP/locked-cache-time"
unset NETWORK_CONNECTIONS_CACHE_TEMP_MODE
export NETWORK_COLLECTOR_PROFILE_FILE="$PROFILE_FILE"
export NETWORK_COLLECTOR_PROFILE_RUN_ID=locked_pid_temp
export NETWORK_COLLECTOR_PROFILE_KIND=network_connections
: > "$PROCESS_LOG"
result="$(get_network_connections "$cache" "$cache_time")"
[[ "$result" == '[{"name":"Home WiFi","type":"󰖩","kind":"wifi","status":"on","device":"wlan0"},{"name":"Work VPN","type":"󰠥","kind":"wireguard","status":"off","device":""}]' ]] || fail "unexpected locked result: $result"
[[ -f "$cache" && ! -L "$cache" && ! -e "$cache_time" ]] || fail 'locked PID temp did not publish one envelope'
[[ "$(grep -c '^flock$' "$PROCESS_LOG" || true)" == 1 ]] || fail 'locked PID temp did not acquire exactly one flock'
[[ "$(grep -c '^mktemp$' "$PROCESS_LOG" || true)" == 0 ]] || fail 'locked PID temp unexpectedly invoked mktemp'
[[ "$(grep -c '^mv$' "$PROCESS_LOG" || true)" == 1 ]] || fail 'locked PID temp did not perform exactly one atomic mv'
grep -q $'\tconnections_cache_pid_temp\t1$' "$PROFILE_FILE" || fail 'default locked PID temp profiling event is missing'
shopt -s nullglob
leftovers=("$cache".tmp.*)
shopt -u nullglob
((${#leftovers[@]} == 0)) || fail 'temporary PID file remained after successful atomic rename'

# Direct internal calls without a held lock must retain the random mktemp
# fallback even though PID temp is now the default.
unlocked_cache="$TMP/unlocked-cache.json"
unlocked_time="$TMP/unlocked-cache-time"
: > "$PROCESS_LOG"
_get_network_connections_unlocked "$unlocked_cache" "$unlocked_time" 0 >/dev/null
[[ "$(grep -c '^mktemp$' "$PROCESS_LOG" || true)" == 1 ]] || fail 'unlocked caller did not use random mktemp fallback'
[[ -f "$unlocked_cache" ]] || fail 'unlocked mktemp fallback did not publish the cache'

# A failed O_EXCL creation under the lock must fall back to random mktemp,
# while keeping the envelope publication atomic.
fallback_cache="$TMP/pid-collision-fallback-cache.json"
fallback_time="$TMP/pid-collision-fallback-time"
_network_connections_create_pid_temp() { return 1; }
: > "$PROCESS_LOG"
get_network_connections "$fallback_cache" "$fallback_time" >/dev/null
unset -f _network_connections_create_pid_temp
[[ "$(grep -c '^mktemp$' "$PROCESS_LOG" || true)" == 1 ]] || fail 'PID temp creation failure did not fall back to random mktemp'
[[ "$(grep -c '^mv$' "$PROCESS_LOG" || true)" == 1 ]] || fail 'PID temp fallback lost atomic rename'
[[ -f "$fallback_cache" && ! -e "$fallback_time" ]] || fail 'PID temp fallback did not publish a complete envelope'

# Explicit `mktemp` mode remains a supported rollback and uses the old writer.
rollback_cache="$TMP/rollback-cache.json"
rollback_time="$TMP/rollback-cache-time"
: > "$PROCESS_LOG"
NETWORK_CONNECTIONS_CACHE_TEMP_MODE=mktemp get_network_connections "$rollback_cache" "$rollback_time" >/dev/null
[[ "$(grep -c '^mktemp$' "$PROCESS_LOG" || true)" == 1 ]] || fail 'explicit mktemp mode did not use the old writer'
[[ "$(grep -c '^mv$' "$PROCESS_LOG" || true)" == 1 ]] || fail 'explicit mktemp mode lost atomic rename'

echo 'System monitor Networks default PID-qualified temp: O_EXCL collision safety, permissions, atomic mv, unlocked fallback and explicit mktemp rollback: OK'
