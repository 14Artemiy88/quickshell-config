#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
CONNECTIONS_SCRIPT="$ROOT/scripts/system_monitor.d/network_connections.sh"
TMP="$(mktemp -d)"
collector_pid=""
nmcli_pid=""
cleanup() {
    [[ -z "$collector_pid" ]] || kill -TERM -- "-$collector_pid" 2>/dev/null || kill -TERM "$collector_pid" 2>/dev/null || true
    [[ -z "$collector_pid" ]] || wait "$collector_pid" 2>/dev/null || true
    [[ -z "$nmcli_pid" ]] || kill -KILL "$nmcli_pid" 2>/dev/null || true
    rm -rf -- "$TMP"
}
trap cleanup EXIT
fail() { printf 'System monitor network shutdown cleanup: FAIL: %s\n' "$*" >&2; exit 1; }

command -v timeout >/dev/null 2>&1 || fail 'GNU timeout is required'
mkdir -p "$TMP/bin"
REAL_SLEEP="$(command -v sleep)"
cat > "$TMP/bin/nmcli" <<'MOCK_NMCLI'
#!/usr/bin/env bash
printf '%s\n' "$BASHPID" > "$NETWORK_NMCLI_PID_FILE"
exec "$NETWORK_REAL_SLEEP" 30
MOCK_NMCLI
chmod +x "$TMP/bin/nmcli"
export NETWORK_NMCLI_PID_FILE="$TMP/nmcli.pid"
export NETWORK_REAL_SLEEP="$REAL_SLEEP"
export PATH="$TMP/bin:$PATH"
export NETWORK_CONNECTIONS_NMCLI_TIMEOUT=60s

# Start the actual collector in a distinct job-control process group, matching
# System Monitor's launch contract. With plain GNU timeout, nmcli is moved into
# a second process group and survives a signal sent to the collector group.
set -m
(
    source "$CONNECTIONS_SCRIPT"
    get_network_connections "$TMP/cache.json" "$TMP/cache-time" >/dev/null
) &
collector_pid=$!
for ((attempt = 0; attempt < 100; attempt++)); do
    [[ -s "$NETWORK_NMCLI_PID_FILE" ]] && break
    sleep 0.02
done
[[ -s "$NETWORK_NMCLI_PID_FILE" ]] || fail 'nmcli did not start'
nmcli_pid="$(<"$NETWORK_NMCLI_PID_FILE")"
[[ "$nmcli_pid" =~ ^[0-9]+$ ]] || fail "invalid nmcli PID: $nmcli_pid"

proc_pgid() {
    local pid="$1" stat_line stat_rest state ppid pgid
    [[ -r "/proc/$pid/stat" ]] || return 1
    IFS= read -r stat_line < "/proc/$pid/stat" || return 1
    stat_rest="${stat_line##*) }"
    read -r state ppid pgid _ <<< "$stat_rest"
    printf '%s' "$pgid"
}

collector_pgid="$(proc_pgid "$collector_pid")" || fail 'collector process disappeared before shutdown'
nmcli_pgid="$(proc_pgid "$nmcli_pid")" || fail 'nmcli process disappeared before shutdown check'
[[ "$collector_pgid" == "$collector_pid" ]] || fail 'collector is not the leader of its own process group'
[[ "$nmcli_pgid" == "$collector_pgid" ]] || fail "nmcli escaped collector group (collector=$collector_pgid nmcli=$nmcli_pgid)"

kill -TERM -- "-$collector_pgid"
wait "$collector_pid" 2>/dev/null || true
collector_pid=""

# A killed child may briefly remain as a zombie until reaped by its new parent;
# only a live process is a shutdown leak.
for ((attempt = 0; attempt < 50; attempt++)); do
    if [[ ! -r "/proc/$nmcli_pid/stat" ]]; then
        nmcli_pid=""
        break
    fi
    stat_line="$(<"/proc/$nmcli_pid/stat")"
    stat_rest="${stat_line##*) }"
    read -r state _ <<< "$stat_rest"
    if [[ "$state" == Z ]]; then
        nmcli_pid=""
        break
    fi
    sleep 0.02
done
[[ -z "$nmcli_pid" ]] || fail "nmcli process $nmcli_pid survived Network System Monitor shutdown"

printf 'System monitor network shutdown cleanup: timeout and nmcli share collector process group and stop together: OK\n'
