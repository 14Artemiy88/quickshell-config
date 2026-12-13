#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
export HOME="$work/home"
export XDG_CONFIG_HOME="$HOME/config" XDG_DATA_HOME="$HOME/share" XDG_STATE_HOME="$HOME/state" XDG_CACHE_HOME="$HOME/cache"
export XDG_RUNTIME_DIR="$work/runtime"
export TIMER_BOOTTIME_FILE="$work/uptime"
mkdir -p "$HOME" "$XDG_RUNTIME_DIR/timer" "$work/bin"
printf '12345.67 2345.67\n' > "$TIMER_BOOTTIME_FILE"
source "$ROOT/scripts/timer.d/common.sh"
fail() { printf 'Timer daemon idle lock fast path: FAIL: %s\n' "$1" >&2; exit 1; }
real_sleep="$(command -v sleep)"
real_flock="$(command -v flock)"
export TIMER_TEST_REAL_SLEEP="$real_sleep" TIMER_TEST_REAL_FLOCK="$real_flock"
export TIMER_TEST_SLEEP_COUNT="$work/sleep-count"
export TIMER_TEST_FLOCK_LOG="$work/flock.log"
export TIMER_TEST_TIMER_ROOT="$XDG_RUNTIME_DIR/timer"
export TIMER_TEST_BOOTTIME_FILE="$TIMER_BOOTTIME_FILE"
cat > "$work/bin/flock" <<'WRAPPER'
#!/bin/sh
printf 'flock\n' >> "$TIMER_TEST_FLOCK_LOG"
exec "$TIMER_TEST_REAL_FLOCK" "$@"
WRAPPER
cat > "$work/bin/sleep" <<'WRAPPER'
#!/bin/sh
count=0
if [ -f "$TIMER_TEST_SLEEP_COUNT" ]; then IFS= read -r count < "$TIMER_TEST_SLEEP_COUNT" || count=0; fi
count=$((count + 1))
printf '%s\n' "$count" > "$TIMER_TEST_SLEEP_COUNT"
# Publish a timer after the first empty snapshot. The daemon must detect it on
# the next one-second pass and resume the ordinary locked snapshot path.
if [ "$count" -eq 1 ] && [ "${TIMER_TEST_ADD_AFTER_IDLE:-0}" = 1 ]; then
    IFS=' ' read -r uptime _ < "$TIMER_TEST_BOOTTIME_FILE"
    now=${uptime%%.*}
    printf '60 %s 0 aabbcc 0 added-after-idle\n' "$((now + 3600))" > "$TIMER_TEST_TIMER_ROOT/active-after-idle"
fi
if [ "$count" -ge 3 ]; then kill -TERM "$PPID" 2>/dev/null || true; fi
exit 0
WRAPPER
chmod +x "$work/bin/flock" "$work/bin/sleep"

run_daemon_case() {
    local name="$1" add_after_idle="$2" expected_locks="$3" out="$work/$1.out" pid i lock_count
    rm -f -- "$TIMER_TEST_SLEEP_COUNT" "$TIMER_TEST_FLOCK_LOG"
    rm -f -- "$TIMER_TEST_TIMER_ROOT"/* "$TIMER_TEST_TIMER_ROOT"/.[!.]* "$TIMER_TEST_TIMER_ROOT"/..?* 2>/dev/null || true
    if [[ "$add_after_idle" == 0 ]]; then
        # Hidden metadata must not be mistaken for visible timer records.
        : > "$TIMER_TEST_TIMER_ROOT/.state.lock"
        : > "$TIMER_TEST_TIMER_ROOT/.elapsed-orphan"
        : > "$TIMER_TEST_TIMER_ROOT/.timer-write-stale"
    fi
    export TIMER_TEST_ADD_AFTER_IDLE="$add_after_idle"
    PATH="$work/bin:$PATH" bash -c 'source "$1/scripts/timer.d/common.sh"; source "$1/scripts/timer.d/daemon.sh"; run_daemon' _ "$ROOT" > "$out" 2>&1 &
    pid=$!
    for ((i = 0; i < 200; i++)); do
        [[ -f "$TIMER_TEST_SLEEP_COUNT" ]] && [[ "$(<"$TIMER_TEST_SLEEP_COUNT")" -ge 3 ]] && break
        "$real_sleep" 0.02
        kill -0 "$pid" 2>/dev/null || break
    done
    wait "$pid" 2>/dev/null || true
    [[ -f "$TIMER_TEST_SLEEP_COUNT" && "$(<"$TIMER_TEST_SLEEP_COUNT")" -ge 3 ]] || fail "$name daemon did not complete three cycles"
    lock_count=0
    [[ ! -f "$TIMER_TEST_FLOCK_LOG" ]] || lock_count="$(wc -l < "$TIMER_TEST_FLOCK_LOG")"
    [[ "$lock_count" == "$expected_locks" ]] || fail "$name expected $expected_locks flock launches, got $lock_count"
    [[ "$(wc -l < "$out")" -ge 3 ]] || fail "$name daemon did not emit three snapshots"
    if [[ "$add_after_idle" == 1 ]]; then
        local first second third
        { IFS= read -r first; IFS= read -r second; IFS= read -r third; } < "$out"
        [[ "$first" == '[]' ]] || fail 'first idle snapshot was not empty'
        printf '%s\n' "$second" | grep -q 'added-after-idle' || fail 'new timer was not detected on the next poll'
        printf '%s\n' "$third" | grep -q 'added-after-idle' || fail 'active timer disappeared on the following poll'
    else
        [[ "$(grep -Fxc '[]' "$out" || true)" -eq 3 ]] || fail 'idle daemon did not emit three empty snapshots'
    fi
}

run_daemon_case idle-no-lock 0 0
run_daemon_case idle-to-active 1 2

echo 'Timer daemon idle lock fast path: OK'
