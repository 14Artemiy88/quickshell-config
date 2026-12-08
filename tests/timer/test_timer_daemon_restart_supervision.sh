#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
WIDGET="$ROOT/components/TimerWidget.qml"
HELPER="$ROOT/js/timer/TimerDaemonLifecycle.js"
DAEMON="$ROOT/scripts/timer"
QML_SUITE="$ROOT/tests/qml/timer/daemon_restart.qml"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
CHECK="$ROOT/CHECK.sh"

for file in "$WIDGET" "$HELPER" "$DAEMON" "$QML_SUITE" "$RUNNER"; do
    [[ -s "$file" ]] || { printf 'Timer daemon restart supervision: missing %s\n' "$file" >&2; exit 1; }
done

qsw_assert_contains "$WIDGET" 'import "../js/timer/TimerDaemonLifecycle.js" as TimerDaemonLifecycle' 'TimerWidget imports the daemon recovery policy'
qsw_assert_contains "$WIDGET" 'running: Settings.loaded && Settings.timer && !root.timerDaemonRestartScheduled' 'the daemon runs only when Timer is enabled and no retry delay is pending'
qsw_assert_contains "$WIDGET" 'onRunningChanged:' 'unexpected Process exits schedule daemon recovery'
qsw_assert_contains "$WIDGET" 'TimerDaemonLifecycle.shouldKeepDaemonRunning(Settings.loaded, Settings.timer)' 'settings-driven stops are not mistaken for daemon failures'
qsw_assert_contains "$WIDGET" 'TimerDaemonLifecycle.restartDelayMs(root.timerDaemonRestartAttempt)' 'restarts use bounded exponential backoff'
qsw_assert_contains "$WIDGET" 'root.timerDaemonRestartAttempt = 0' 'a valid daemon snapshot resets the retry backoff'
qsw_assert_contains "$WIDGET" 'root.resetTimerDaemonRecovery()' 'settings reload or disabling Timer cancels pending retries'
qsw_assert_contains "$HELPER" 'function restartDelayMs(attempt)' 'restart delay policy is independently testable'
qsw_assert_contains "$HELPER" 'Math.min(15000, 1000 * Math.pow(2, normalizedAttempt(attempt)))' 'retry delay is capped at fifteen seconds'

registered="$(grep -Fxc 'run_test "$ROOT/tests/timer/test_timer_daemon_restart_supervision.sh"' "$CHECK" || true)"
[[ "$registered" == 1 ]] || { echo 'Timer daemon restart supervision test must be registered exactly once' >&2; exit 1; }
qsw_assert_delimiter_balance "$HELPER" 'Timer daemon lifecycle helper delimiters'
qsw_assert_delimiter_balance "$QML_SUITE" 'Timer daemon restart QML suite delimiters'
bash -n "$DAEMON" "$ROOT/scripts/timer.d/daemon.sh" "$RUNNER"

# Exercise the real persistent daemon across two process lifetimes. Active time
# must continue to count down from its stored boot-time deadline, while paused
# time stays frozen at its stored boot-time pause marker.
work="$(mktemp -d)"
daemon_pid=""
cleanup() {
    if [[ -n "$daemon_pid" ]] && kill -0 "$daemon_pid" 2>/dev/null; then
        kill -TERM "$daemon_pid" 2>/dev/null || true
        wait "$daemon_pid" 2>/dev/null || true
    fi
    rm -rf -- "$work"
}
trap cleanup EXIT
export HOME="$work/home"
export XDG_CONFIG_HOME="$HOME/config" XDG_DATA_HOME="$HOME/share" XDG_STATE_HOME="$HOME/state" XDG_CACHE_HOME="$HOME/cache"
export XDG_RUNTIME_DIR="$work/runtime"
mkdir -p "$HOME" "$XDG_RUNTIME_DIR/timer"
source "$ROOT/scripts/env"
source "$ROOT/scripts/timer.d/common.sh"
now="$(timer_boottime)"
active_file="$XDG_RUNTIME_DIR/timer/restart-active"
paused_file="$XDG_RUNTIME_DIR/timer/restart-paused"
printf '10 %s 0 aabbcc 0 Active\n' "$((now + 600))" > "$active_file"
printf '5 %s 0 00aabb %s Paused\n' "$((now + 300))" "$((now - 60))" > "$paused_file"

start_daemon_snapshot() {
    local output="$1" attempt
    "$DAEMON" > "$output" 2>"$output.stderr" &
    daemon_pid=$!
    for ((attempt = 0; attempt < 80; ++attempt)); do
        if [[ -s "$output" ]]; then
            IFS= read -r RESTART_SNAPSHOT < "$output"
            jq -e 'type == "array"' <<< "$RESTART_SNAPSHOT" >/dev/null || {
                cat "$output.stderr" >&2
                return 1
            }
            return 0
        fi
        if ! kill -0 "$daemon_pid" 2>/dev/null; then
            wait "$daemon_pid" || true
            daemon_pid=""
            cat "$output.stderr" >&2
            return 1
        fi
        sleep 0.05
    done
    return 1
}
stop_daemon() {
    [[ -n "$daemon_pid" ]] || return 0
    kill -TERM "$daemon_pid" 2>/dev/null || true
    wait "$daemon_pid" 2>/dev/null || true
    daemon_pid=""
}

start_daemon_snapshot "$work/first.json" || { echo 'Timer daemon did not publish its first snapshot' >&2; exit 1; }
first="$RESTART_SNAPSHOT"
jq -e --arg active "$active_file" --arg paused "$paused_file" '
    length == 2
    and any(.[]; .file == $active and .paused == 0 and .ding == 0)
    and any(.[]; .file == $paused and .paused == 1 and .timer == "PAUSED" and .ding == 0)
' <<< "$first" >/dev/null || { echo 'Initial daemon snapshot did not contain the expected active and paused timers' >&2; exit 1; }
first_active="$(jq -r --arg file "$active_file" '.[] | select(.file == $file) | .remaining_seconds' <<< "$first")"
first_paused="$(jq -r --arg file "$paused_file" '.[] | select(.file == $file) | .remaining_seconds' <<< "$first")"
stop_daemon

start_daemon_snapshot "$work/second.json" || { echo 'Timer daemon did not recover after process restart' >&2; exit 1; }
second="$RESTART_SNAPSHOT"
second_active="$(jq -r --arg file "$active_file" '.[] | select(.file == $file) | .remaining_seconds' <<< "$second")"
second_paused="$(jq -r --arg file "$paused_file" '.[] | select(.file == $file) | .remaining_seconds' <<< "$second")"
[[ "$first_paused" == "$second_paused" ]] || { printf 'Paused timer changed across daemon restart: %s -> %s\n' "$first_paused" "$second_paused" >&2; exit 1; }
active_delta=$((first_active - second_active))
((active_delta >= 0 && active_delta <= 3)) || { printf 'Active timer did not resume from boot time: %s -> %s\n' "$first_active" "$second_active" >&2; exit 1; }
jq -e --arg active "$active_file" --arg paused "$paused_file" '
    length == 2
    and any(.[]; .file == $active and .paused == 0 and .ding == 0)
    and any(.[]; .file == $paused and .paused == 1 and .timer == "PAUSED" and .ding == 0)
' <<< "$second" >/dev/null || { echo 'Restarted daemon changed timer identity or state' >&2; exit 1; }
stop_daemon

# A completed timer's persisted ding bit prevents duplicate completion on the
# next daemon lifetime.
now="$(timer_boottime)"
expired_file="$XDG_RUNTIME_DIR/timer/restart-expired"
printf '1 %s 0 aabbcc 0 Expired\n' "$((now - 2))" > "$expired_file"
start_daemon_snapshot "$work/third.json" || { echo 'Timer daemon did not start for expiration persistence check' >&2; exit 1; }
jq -e --arg file "$expired_file" 'any(.[]; .file == $file and .ding == 1)' <<< "$RESTART_SNAPSHOT" >/dev/null || { echo 'First expiration was not committed to timer state' >&2; exit 1; }
stop_daemon
start_daemon_snapshot "$work/fourth.json" || { echo 'Timer daemon did not restart for expiration persistence check' >&2; exit 1; }
expired_ding="$(jq -r --arg file "$expired_file" '.[] | select(.file == $file) | .ding' <<< "$RESTART_SNAPSHOT")"
[[ "$expired_ding" == 1 ]] || { echo 'Completed timer ding state was lost after daemon restart' >&2; exit 1; }
stop_daemon

echo 'Timer daemon restart supervision and persistent active/paused/completed state: OK'
