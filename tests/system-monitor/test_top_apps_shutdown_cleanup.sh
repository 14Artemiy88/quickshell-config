#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
fail() { printf 'Top Apps shutdown cleanup: FAIL: %s\n' "$*" >&2; exit 1; }
command -v flock >/dev/null 2>&1 || fail 'flock is required for the Top Apps state lock'
TMP="$(mktemp -d)"
RUNTIME="$TMP/runtime"
BIN="$TMP/bin"
mkdir -p "$RUNTIME" "$BIN" "$TMP/tmp"
export XDG_RUNTIME_DIR="$RUNTIME" TMPDIR="$TMP/tmp"
REAL_FLOCK="$(command -v flock)"
export REAL_FLOCK
export FLOCK_PID_LOG="$TMP/flock.pid"
export AWK_STARTED="$TMP/awk.started"
REAL_AWK="$(command -v awk)"
export REAL_AWK
cat > "$BIN/flock" <<'MOCK_FLOCK'
#!/usr/bin/env bash
printf '%s\n' "$BASHPID" > "$FLOCK_PID_LOG"
exec "$REAL_FLOCK" "$@"
MOCK_FLOCK
cat > "$BIN/awk" <<'MOCK_AWK'
#!/usr/bin/env bash
printf '%s\n' "$BASHPID" > "$AWK_STARTED"
sleep 30
exec "$REAL_AWK" "$@"
MOCK_AWK
chmod +x "$BIN/flock" "$BIN/awk"
export PATH="$BIN:$PATH"

state_file="$RUNTIME/quickshell-top-apps-cpu-$(id -u).tsv"
lock_file="${state_file}.lock"
holder_ready="$TMP/holder.ready"
(
    exec 8>"$lock_file"
    "$REAL_FLOCK" -x 8
    : > "$holder_ready"
    sleep 30
) &
holder_pid=$!
monitor_pid=''
watchdog_pid=''
finish() {
    [[ -z "$monitor_pid" ]] || kill -TERM "$monitor_pid" 2>/dev/null || true
    [[ -z "$holder_pid" ]] || kill -TERM "$holder_pid" 2>/dev/null || true
    [[ -z "$watchdog_pid" ]] || kill -TERM "$watchdog_pid" 2>/dev/null || true
    [[ -z "$monitor_pid" ]] || wait "$monitor_pid" 2>/dev/null || true
    [[ -z "$holder_pid" ]] || wait "$holder_pid" 2>/dev/null || true
    [[ -z "$watchdog_pid" ]] || wait "$watchdog_pid" 2>/dev/null || true
    rm -rf -- "$TMP"
}
trap finish EXIT

wait_for_file() {
    local file="$1" label="$2"
    for ((attempt = 0; attempt < 200; attempt++)); do
        [[ -e "$file" ]] && return 0
        sleep 0.01
    done
    fail "timed out waiting for $label"
}

assert_snapshot_temps_clean() {
    for ((attempt = 0; attempt < 100; attempt++)); do
        if ! find "$RUNTIME" -mindepth 1 -maxdepth 1 -type f \
            \( -name 'top-apps-snapshot.*.previous' -o -name 'top-apps-snapshot.*.state' \) \
            -print -quit | grep -q .; then
            return 0
        fi
        sleep 0.02
    done
    fail 'cancelled Top Apps poll left a temporary snapshot file behind'
}

start_shutdown_watchdog() {
    local target_pid="$1"
    (
        sleep 3
        kill -KILL "$target_pid" 2>/dev/null || true
    ) &
    watchdog_pid=$!
}

stop_monitor() {
    local expected_pid="$1" status
    kill -TERM "$expected_pid"
    if wait "$expected_pid"; then
        fail 'System Monitor ignored SIGTERM'
    else
        status=$?
        [[ "$status" == 143 ]] || fail "System Monitor exited with $status instead of 143 during cancellation"
    fi
    monitor_pid=''
    kill -TERM "$watchdog_pid" 2>/dev/null || true
    wait "$watchdog_pid" 2>/dev/null || true
    watchdog_pid=''
    assert_snapshot_temps_clean
}

wait_for_file "$holder_ready" 'the external Top Apps lock holder'

# First cancel a poll while it is blocked in flock. The lock owner is unrelated
# to System Monitor and must survive; the waiting flock child and private temp
# workspace must not.
"$ROOT/scripts/system_monitor" 1 0 0 0 0 1 0 > "$TMP/lock-output" 2> "$TMP/lock-error" &
monitor_pid=$!
wait_for_file "$FLOCK_PID_LOG" 'the Top Apps flock waiter'
# The per-poll path prefix is only a shell variable while waiting for flock;
# no temporary file should be allocated before the single-writer lock is held.
if find "$RUNTIME" -mindepth 1 -maxdepth 1 -type f \
    \( -name 'top-apps-snapshot.*.previous' -o -name 'top-apps-snapshot.*.state' \) \
    -print -quit | grep -q .; then
    fail 'Top Apps allocated snapshot files before acquiring the state lock'
fi
flock_waiter_pid="$(<"$FLOCK_PID_LOG")"
[[ "$flock_waiter_pid" =~ ^[0-9]+$ ]] || fail 'Top Apps flock PID was invalid'
start_shutdown_watchdog "$monitor_pid"
stop_monitor "$monitor_pid"
kill -0 "$holder_pid" 2>/dev/null || fail 'cancelling the waiting poll interrupted the unrelated lock owner'
if [[ -r "/proc/$flock_waiter_pid/stat" ]]; then
    read -r stat_line < "/proc/$flock_waiter_pid/stat" || true
    stat_rest="${stat_line##*) }"
    read -r waiter_state _ <<< "$stat_rest"
    [[ "$waiter_state" == Z ]] || fail "flock waiter $flock_waiter_pid survived cancellation"
fi

# Release the external lock, then cancel a second poll after its temporary
# snapshot files have been allocated and the process-table command has started.
kill -TERM "$holder_pid" 2>/dev/null || true
wait "$holder_pid" 2>/dev/null || true
holder_pid=''
rm -f "$FLOCK_PID_LOG" "$AWK_STARTED"
"$ROOT/scripts/system_monitor" 1 0 0 0 1 0 0 > "$TMP/active-output" 2> "$TMP/active-error" &
monitor_pid=$!
wait_for_file "$AWK_STARTED" 'the active Top Apps procfs scan'
state_temp="$(find "$RUNTIME" -mindepth 1 -maxdepth 1 -type f -name 'top-apps-snapshot.*.state' -print -quit)"
previous_temp="$(find "$RUNTIME" -mindepth 1 -maxdepth 1 -type f -name 'top-apps-snapshot.*.previous' -print -quit)"
[[ -n "$state_temp" && -n "$previous_temp" ]] || fail 'active Top Apps poll did not create both private snapshot files'
[[ "$(stat -c '%a' "$state_temp")" == 600 ]] || fail 'snapshot state temp file is not mode 0600'
[[ "$(stat -c '%a' "$previous_temp")" == 600 ]] || fail 'snapshot previous temp file is not mode 0600'
start_shutdown_watchdog "$monitor_pid"
stop_monitor "$monitor_pid"

printf 'Top Apps shutdown cleanup: lock-wait cancellation, active snapshot cleanup and unrelated lock-owner isolation: OK\n'
