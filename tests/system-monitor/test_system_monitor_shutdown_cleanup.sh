#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
nested_parent_pid=""
top_apps_pid=""
unrelated_pid=""
stubborn_parent_pid=""
stubborn_child_pid=""
cleanup_test_processes() {
    [[ -z "$nested_parent_pid" ]] || kill -TERM "$nested_parent_pid" 2>/dev/null || true
    [[ -z "$top_apps_pid" ]] || kill -TERM -- "-$top_apps_pid" 2>/dev/null || true
    [[ -z "$unrelated_pid" ]] || kill "$unrelated_pid" 2>/dev/null || true
    [[ -z "$stubborn_parent_pid" ]] || kill -TERM "$stubborn_parent_pid" 2>/dev/null || true
    [[ -z "$stubborn_child_pid" ]] || kill -KILL "$stubborn_child_pid" 2>/dev/null || true
    [[ -z "$nested_parent_pid" ]] || wait "$nested_parent_pid" 2>/dev/null || true
    [[ -z "$unrelated_pid" ]] || wait "$unrelated_pid" 2>/dev/null || true
    [[ -z "$stubborn_parent_pid" ]] || wait "$stubborn_parent_pid" 2>/dev/null || true
    rm -rf -- "$TMP"
}
trap cleanup_test_processes EXIT
fail() { printf 'System Monitor shutdown cleanup: FAIL: %s\n' "$*" >&2; exit 1; }

# Run an isolated copy with a deliberately long-running collector. The test
# verifies the actual process lifecycle without depending on a live desktop
# session, NetworkManager, PulseAudio, or the user's runtime directory.
STUB="$TMP/stub"
mkdir -p "$STUB/system_monitor.d" "$TMP/runtime-tmp" "$TMP/runtime"
cp "$ROOT/scripts/system_monitor" "$STUB/system_monitor"
: > "$STUB/env"
cat > "$STUB/system_monitor.d/common.sh" <<'STUB_COMMON'
system_monitor_assemble_payload() { printf '{}\n'; }
STUB_COMMON
cat > "$STUB/system_monitor.d/network_stat.sh" <<'STUB_NETWORK_STAT'
get_network_stat() {
    printf '%s\n' "$BASHPID" > "$SYSTEM_MONITOR_COLLECTOR_PID_FILE"
    exec sleep 30
}
STUB_NETWORK_STAT
: > "$STUB/system_monitor.d/top_apps.sh"
: > "$STUB/system_monitor.d/volumes.sh"
: > "$STUB/system_monitor.d/network_connections.sh"

export TMPDIR="$TMP/runtime-tmp"
export XDG_RUNTIME_DIR="$TMP/runtime"
export SYSTEM_MONITOR_COLLECTOR_PID_FILE="$TMP/collector.pid"
"$STUB/system_monitor" 0 1 0 0 > "$TMP/output" 2> "$TMP/error" &
parent_pid=$!

for ((attempt = 0; attempt < 100; attempt++)); do
    [[ -s "$SYSTEM_MONITOR_COLLECTOR_PID_FILE" ]] && break
    sleep 0.02
done
[[ -s "$SYSTEM_MONITOR_COLLECTOR_PID_FILE" ]] || {
    kill -TERM "$parent_pid" 2>/dev/null || true
    wait "$parent_pid" 2>/dev/null || true
    fail 'long-running collector did not start'
}
collector_pid="$(<"$SYSTEM_MONITOR_COLLECTOR_PID_FILE")"
[[ "$collector_pid" =~ ^[0-9]+$ ]] || fail "collector PID was invalid: $collector_pid"
kill -0 "$collector_pid" 2>/dev/null || fail 'collector exited before shutdown was requested'

kill -TERM "$parent_pid"
if wait "$parent_pid"; then
    fail 'parent ignored SIGTERM'
else
    status=$?
    [[ "$status" -eq 143 ]] || fail "parent exited with $status instead of 143"
fi

if kill -0 "$collector_pid" 2>/dev/null; then
    fail "collector $collector_pid survived parent shutdown"
fi
if find "$TMPDIR" -mindepth 1 -maxdepth 1 -type d -print -quit | grep -q .; then
    fail 'temporary collector directory remained after shutdown'
fi

printf 'System Monitor shutdown cleanup: collector cancellation and temporary-directory cleanup: OK\n'

# 2) A Top Apps collector can be inside nested command substitutions when
# Quickshell disables the module. Every descendant must share the collector's
# private process group and stop without delaying the owning Process shutdown.
STUB_NESTED="$TMP/nested-stub"
mkdir -p "$STUB_NESTED/system_monitor.d" "$TMP/nested-runtime-tmp" "$TMP/nested-runtime"
cp "$ROOT/scripts/system_monitor" "$STUB_NESTED/system_monitor"
: > "$STUB_NESTED/env"
cat > "$STUB_NESTED/system_monitor.d/common.sh" <<'STUB_NESTED_COMMON'
system_monitor_assemble_payload() { printf '{}\n'; }
STUB_NESTED_COMMON
: > "$STUB_NESTED/system_monitor.d/network_stat.sh"
cat > "$STUB_NESTED/system_monitor.d/top_apps.sh" <<'STUB_NESTED_TOP_APPS'
get_top_apps() {
    printf '%s\n' "$BASHPID" > "$SYSTEM_MONITOR_TOP_APPS_PID_FILE"
    local captured
    captured="$(
        printf '%s\n' "$BASHPID" > "$SYSTEM_MONITOR_NESTED_SHELL_PID_FILE"
        sleep 30 &
        printf '%s\n' "$!" > "$SYSTEM_MONITOR_NESTED_CHILD_PID_FILE"
        wait "$!"
    )"
}
STUB_NESTED_TOP_APPS
: > "$STUB_NESTED/system_monitor.d/volumes.sh"
: > "$STUB_NESTED/system_monitor.d/network_connections.sh"

export SYSTEM_MONITOR_TOP_APPS_PID_FILE="$TMP/top-apps.pid"
export SYSTEM_MONITOR_NESTED_SHELL_PID_FILE="$TMP/nested-shell.pid"
export SYSTEM_MONITOR_NESTED_CHILD_PID_FILE="$TMP/nested-child.pid"
"$STUB_NESTED/system_monitor" 1 0 0 0 1 0 0 > "$TMP/nested-output" 2> "$TMP/nested-error" &
nested_parent_pid=$!
for ((attempt = 0; attempt < 100; attempt++)); do
    [[ -s "$SYSTEM_MONITOR_NESTED_CHILD_PID_FILE" ]] && break
    sleep 0.02
done
[[ -s "$SYSTEM_MONITOR_TOP_APPS_PID_FILE" && -s "$SYSTEM_MONITOR_NESTED_SHELL_PID_FILE" && -s "$SYSTEM_MONITOR_NESTED_CHILD_PID_FILE" ]] \
    || fail 'nested Top Apps collector did not start all process levels'
top_apps_pid="$(<"$SYSTEM_MONITOR_TOP_APPS_PID_FILE")"
nested_shell_pid="$(<"$SYSTEM_MONITOR_NESTED_SHELL_PID_FILE")"
nested_child_pid="$(<"$SYSTEM_MONITOR_NESTED_CHILD_PID_FILE")"

proc_pgid() {
    local pid="$1" stat_line stat_rest state ppid pgid
    IFS= read -r stat_line < "/proc/$pid/stat" || return 1
    stat_rest="${stat_line##*) }"
    read -r state ppid pgid _ <<< "$stat_rest"
    printf '%s' "$pgid"
}
[[ "$(proc_pgid "$top_apps_pid")" == "$top_apps_pid" ]] \
    || fail 'Top Apps collector is not the leader of its private process group'
[[ "$(proc_pgid "$nested_shell_pid")" == "$top_apps_pid" ]] \
    || fail 'nested command-substitution shell escaped the collector process group'
[[ "$(proc_pgid "$nested_child_pid")" == "$top_apps_pid" ]] \
    || fail 'nested external child escaped the collector process group'

sleep 30 &
unrelated_pid=$!
kill -TERM "$nested_parent_pid"
if wait "$nested_parent_pid"; then
    fail 'nested System Monitor parent ignored SIGTERM'
else
    status=$?
    [[ "$status" -eq 143 ]] || fail "nested System Monitor parent exited with $status instead of 143"
fi
nested_parent_pid=""

pid_stopped() {
    local pid="$1" stat_line stat_rest state
    [[ -r "/proc/$pid/stat" ]] || return 0
    IFS= read -r stat_line < "/proc/$pid/stat" || return 0
    stat_rest="${stat_line##*) }"
    read -r state _ <<< "$stat_rest"
    [[ "$state" == Z ]] || return 1
}
for pid in "$top_apps_pid" "$nested_shell_pid" "$nested_child_pid"; do
    pid_stopped "$pid" || fail "collector descendant $pid remained active after shutdown"
done
kill -0 "$unrelated_pid" 2>/dev/null || fail 'collector shutdown affected an unrelated process'
kill "$unrelated_pid" 2>/dev/null || true
wait "$unrelated_pid" 2>/dev/null || true
unrelated_pid=""

printf 'System Monitor shutdown cleanup: nested collector process-group cancellation: OK\n'

# 3) A nested helper can ignore TERM. The owner must escalate after a short
# grace period rather than waiting forever for a collector that cannot finish.
STUB_STUBBORN="$TMP/stubborn-stub"
mkdir -p "$STUB_STUBBORN/system_monitor.d" "$TMP/stubborn-runtime-tmp" "$TMP/stubborn-runtime"
cp "$ROOT/scripts/system_monitor" "$STUB_STUBBORN/system_monitor"
: > "$STUB_STUBBORN/env"
cat > "$STUB_STUBBORN/system_monitor.d/common.sh" <<'STUB_STUBBORN_COMMON'
system_monitor_assemble_payload() { printf '{}\n'; }
STUB_STUBBORN_COMMON
cat > "$STUB_STUBBORN/system_monitor.d/network_stat.sh" <<'STUB_STUBBORN_NETWORK_STAT'
get_network_stat() {
    (
        trap '' TERM
        printf '%s\n' "$BASHPID" > "$SYSTEM_MONITOR_STUBBORN_PID_FILE"
        exec "$SYSTEM_MONITOR_REAL_SLEEP" 30
    ) &
    wait "$!"
}
STUB_STUBBORN_NETWORK_STAT
: > "$STUB_STUBBORN/system_monitor.d/top_apps.sh"
: > "$STUB_STUBBORN/system_monitor.d/volumes.sh"
: > "$STUB_STUBBORN/system_monitor.d/network_connections.sh"
export TMPDIR="$TMP/stubborn-runtime-tmp"
export XDG_RUNTIME_DIR="$TMP/stubborn-runtime"
export SYSTEM_MONITOR_STUBBORN_PID_FILE="$TMP/stubborn.pid"
export SYSTEM_MONITOR_REAL_SLEEP="$(command -v sleep)"
"$STUB_STUBBORN/system_monitor" 0 1 0 0 > "$TMP/stubborn-output" 2> "$TMP/stubborn-error" &
stubborn_parent_pid=$!
for ((attempt = 0; attempt < 100; attempt++)); do
    [[ -s "$SYSTEM_MONITOR_STUBBORN_PID_FILE" ]] && break
    sleep 0.02
done
[[ -s "$SYSTEM_MONITOR_STUBBORN_PID_FILE" ]] || fail 'TERM-ignoring network helper did not start'
stubborn_child_pid="$(<"$SYSTEM_MONITOR_STUBBORN_PID_FILE")"
[[ "$stubborn_child_pid" =~ ^[0-9]+$ ]] || fail "invalid stubborn helper PID: $stubborn_child_pid"
shutdown_started=$SECONDS
kill -TERM "$stubborn_parent_pid"
if wait "$stubborn_parent_pid"; then
    fail 'stubborn System Monitor parent ignored SIGTERM'
else
    status=$?
    [[ "$status" -eq 143 ]] || fail "stubborn System Monitor parent exited with $status instead of 143"
fi
stubborn_parent_pid=""
stat_line=""
if IFS= read -r stat_line < "/proc/$stubborn_child_pid/stat" 2>/dev/null; then
    stat_rest="${stat_line##*) }"
    read -r state _ <<< "$stat_rest"
    [[ "$state" == Z ]] || fail "TERM-ignoring network helper $stubborn_child_pid survived shutdown"
elif kill -0 "$stubborn_child_pid" 2>/dev/null; then
    fail "TERM-ignoring network helper $stubborn_child_pid is alive but its proc state cannot be read"
fi
stubborn_child_pid=""
[[ $((SECONDS - shutdown_started)) -lt 3 ]] || fail 'shutdown escalation exceeded the bounded grace period'
if find "$TMPDIR" -mindepth 1 -maxdepth 1 -type d -print -quit | grep -q .; then
    fail 'temporary directory remained after stubborn helper shutdown'
fi
printf 'System Monitor shutdown cleanup: TERM-ignoring network helper is killed after bounded grace: OK\n'
