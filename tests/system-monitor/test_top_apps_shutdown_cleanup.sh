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
export PS_STARTED="$TMP/ps.started"
cat > "$BIN/flock" <<'MOCK_FLOCK'
#!/usr/bin/env bash
printf '%s\n' "$BASHPID" > "$FLOCK_PID_LOG"
exec "$REAL_FLOCK" "$@"
MOCK_FLOCK
cat > "$BIN/ps" <<'MOCK_PS'
#!/usr/bin/env bash
printf '%s\n' "$BASHPID" > "$PS_STARTED"
sleep 30
MOCK_PS
chmod +x "$BIN/flock" "$BIN/ps"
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

assert_workspace_clean() {
    for ((attempt = 0; attempt < 100; attempt++)); do
        if ! find "$RUNTIME" -mindepth 1 -maxdepth 1 -type d -name 'top-apps-snapshot.*' -print -quit | grep -q .; then
            return 0
        fi
        sleep 0.02
    done
    fail 'cancelled Top Apps poll left its private temporary workspace behind'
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
    assert_workspace_clean
}

wait_for_file "$holder_ready" 'the external Top Apps lock holder'

# First cancel a poll while it is blocked in flock. The lock owner is unrelated
# to System Monitor and must survive; the waiting flock child and private temp
# workspace must not.
"$ROOT/scripts/system_monitor" 1 0 0 0 0 1 0 > "$TMP/lock-output" 2> "$TMP/lock-error" &
monitor_pid=$!
wait_for_file "$FLOCK_PID_LOG" 'the Top Apps flock waiter'
workspace=''
for ((attempt = 0; attempt < 200; attempt++)); do
    workspace="$(find "$RUNTIME" -mindepth 1 -maxdepth 1 -type d -name 'top-apps-snapshot.*' -print -quit)"
    [[ -n "$workspace" ]] && break
    sleep 0.01
done
[[ -n "$workspace" ]] || fail 'timed out waiting for the lock-wait snapshot workspace'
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
rm -f "$FLOCK_PID_LOG" "$PS_STARTED"
"$ROOT/scripts/system_monitor" 1 0 0 0 1 0 0 > "$TMP/active-output" 2> "$TMP/active-error" &
monitor_pid=$!
wait_for_file "$PS_STARTED" 'the active Top Apps process-table scan'
workspace="$(find "$RUNTIME" -mindepth 1 -maxdepth 1 -type d -name 'top-apps-snapshot.*' -print -quit)"
[[ -n "$workspace" ]] || fail 'active Top Apps poll did not create a private workspace'
for expected in top-apps-previous top-apps-current top-apps-state; do
    [[ -e "$workspace/$expected" ]] || fail "active snapshot did not create $expected before ps"
done
start_shutdown_watchdog "$monitor_pid"
stop_monitor "$monitor_pid"

printf 'Top Apps shutdown cleanup: lock-wait cancellation, active snapshot cleanup and unrelated lock-owner isolation: OK\n'
