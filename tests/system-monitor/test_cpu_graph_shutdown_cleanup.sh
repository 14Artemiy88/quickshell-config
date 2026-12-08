#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
fail() { printf 'CPU graph shutdown cleanup: FAIL: %s\n' "$*" >&2; exit 1; }

mkdir -p "$TMP/bin" "$TMP/runtime"
real_sleep="$(command -v sleep)"
cat > "$TMP/bin/sleep" <<'MOCK_SLEEP'
#!/usr/bin/env bash
printf '%s\n' "$BASHPID" > "$CPU_GRAPH_SLEEP_PID_FILE"
exec "$CPU_GRAPH_REAL_SLEEP" "$@"
MOCK_SLEEP
chmod +x "$TMP/bin/sleep"
cat > "$TMP/proc-stat" <<'STAT'
cpu 100 0 100 700 0 0 0 0 0 0
STAT

PATH="$TMP/bin:$PATH" \
CPU_GRAPH_SLEEP_PID_FILE="$TMP/sleep.pid" \
CPU_GRAPH_REAL_SLEEP="$real_sleep" \
CPU_GRAPH_PROC_STAT="$TMP/proc-stat" \
CPU_GRAPH_STATE="$TMP/runtime/state" \
CPU_GRAPH_INTERVAL=30 XDG_RUNTIME_DIR="$TMP/runtime" \
    "$ROOT/scripts/cpu_graph_daemon" > "$TMP/output" 2> "$TMP/error" &
daemon_pid=$!

for _ in {1..200}; do
    [[ -s "$TMP/output" && -s "$TMP/sleep.pid" ]] && break
    command -p sleep 0.01
done
[[ -s "$TMP/output" ]] || fail 'daemon emitted no initial sample'
[[ -s "$TMP/sleep.pid" ]] || fail 'daemon did not enter its sampling wait'
sleep_pid="$(<"$TMP/sleep.pid")"
kill -0 "$sleep_pid" 2>/dev/null || fail 'sampling sleep exited before shutdown'

kill -TERM "$daemon_pid"
if wait "$daemon_pid"; then
    fail 'daemon ignored SIGTERM'
else
    status=$?
    [[ "$status" -eq 143 ]] || fail "daemon exited with $status instead of 143"
fi
if kill -0 "$sleep_pid" 2>/dev/null; then
    fail "sampling sleep $sleep_pid survived daemon shutdown"
fi

printf 'CPU graph shutdown cleanup: direct sleep child is stopped and reaped: OK\n'
