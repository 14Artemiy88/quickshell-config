#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
export HOME="$work/home"
export XDG_CONFIG_HOME="$HOME/config" XDG_DATA_HOME="$HOME/share" XDG_STATE_HOME="$HOME/state" XDG_CACHE_HOME="$HOME/cache"
export XDG_RUNTIME_DIR="$work/runtime"
export TIMER_BOOTTIME_FILE="$work/uptime"
export TIMER_TEST_WALL_NOW_FILE="$work/wall-now"
mkdir -p "$HOME" "$XDG_RUNTIME_DIR" "$work/bin"
source "$ROOT/scripts/env"
source "$ROOT/scripts/timer.d/common.sh"
source "$ROOT/scripts/timer.d/actions.sh"
source "$ROOT/scripts/timer.d/daemon.sh"
fail() { printf 'Timer monotonic clock: FAIL: %s\n' "$1" >&2; exit 1; }
write_uptime() { printf '%s 0.00\n' "$1" > "$TIMER_BOOTTIME_FILE"; }
write_wall() { printf '%s\n' "$1" > "$TIMER_TEST_WALL_NOW_FILE"; }
read_json_field() { jq -r --arg field "$1" '.[$field]' <<< "$2"; }

# Wall-clock access is forbidden for ordinary countdown operations. If any
# operation consults date, this wrapper records it and fails the test.
REAL_DATE="$(command -v date)"
export TIMER_TEST_REAL_DATE="$REAL_DATE" TIMER_TEST_DATE_LOG="$work/date.log"
cat > "$work/bin/date" <<'WRAPPER'
#!/bin/sh
printf 'date %s\n' "$*" >> "$TIMER_TEST_DATE_LOG"
exit 97
WRAPPER
chmod +x "$work/bin/date"
PATH="$work/bin:$PATH"
export PATH

write_uptime 10000.25
write_wall 1800000000
[[ "$(timer_boottime)" == 10000 ]] || fail 'fractional /proc/uptime was not parsed to whole seconds'
"$ROOT/scripts/timer" add 2 wall-clock-safe
mapfile -t timer_files < <(find "$TIMER_DIR" -maxdepth 1 -type f ! -name '.*' -print)
[[ "${#timer_files[@]}" == 1 ]] || fail 'timer add did not create exactly one timer'
active_file="${timer_files[0]}"
read -r total end ding color paused comment < "$active_file"
[[ "$end" == 10120 && "$ding" == 0 ]] || fail "timer deadline is not in boot-time domain: $end"

# Moving wall time forward/backward cannot change the countdown. The fake
# boottime clock advances independently and also models time spent suspended.
write_wall 2000000000
snapshot="$(timer_process_entry "$active_file" 10000)"
[[ "$(read_json_field remaining_seconds "$snapshot")" == 120 ]] || fail 'initial countdown is incorrect'
write_uptime 10060.90
snapshot="$(timer_process_entry "$active_file" 10060)"
[[ "$(read_json_field remaining_seconds "$snapshot")" == 60 ]] || fail 'wall-clock jump altered the countdown'
write_wall 1000000000
write_uptime 10200.00
snapshot="$(timer_process_entry "$active_file" 10200)"
[[ "$(read_json_field ding "$snapshot")" == 1 ]] || fail 'suspend-aware boottime advance did not expire the timer'
[[ "$(timer_process_entry "$active_file" 10201 | jq -r '.ding')" == 1 ]] || fail 'expiration state was not persistent'

# Pause markers and deadlines share the same monotonic domain. Simulate a
# five-minute suspend while paused, then resume without consuming that time.
write_uptime 20000.00
"$ROOT/scripts/timer" add 10 paused-clock
paused_file="$(find "$TIMER_DIR" -maxdepth 1 -type f ! -name '.*' ! -name "${active_file##*/}" -print | head -n 1)"
[[ -n "$paused_file" ]] || fail 'second timer was not created'
"$ROOT/scripts/timer" toggle_pause "$paused_file" || fail 'pause action failed'
IFS=' ' read -r total end ding color paused comment < "$paused_file"
[[ "$paused" == 20000 && "$end" == 20600 ]] || fail 'pause did not store boottime marker/deadline'
write_uptime 23000.00
snapshot="$(timer_process_entry "$paused_file" 23000)"
[[ "$(read_json_field paused "$snapshot")" == 1 && "$(read_json_field remaining_seconds "$snapshot")" == 600 ]] || fail 'paused timer changed during simulated suspend'
"$ROOT/scripts/timer" toggle_pause "$paused_file" || fail 'resume action failed'
IFS=' ' read -r total end ding color paused comment < "$paused_file"
[[ "$paused" == 0 && "$end" == 23600 ]] || fail 'resume did not shift the boottime deadline by paused duration'
snapshot="$(timer_process_entry "$paused_file" 23000)"
[[ "$(read_json_field remaining_seconds "$snapshot")" == 600 ]] || fail 'resumed timer did not retain its remaining duration'

# Alarm-time creation resolves the wall-clock target once, then stores a
# boottime deadline so subsequent clock changes cannot alter the countdown.
PATH="/usr/bin:/bin"
wall_now="$($REAL_DATE '+%s')"
write_wall "$wall_now"
target_epoch="$($REAL_DATE -d 'today 23:59' '+%s')"
if (( target_epoch <= wall_now )); then
    target_epoch="$($REAL_DATE -d 'tomorrow 23:59' '+%s')"
fi
boot_before="$(timer_boottime)"
PATH="/usr/bin:/bin" "$ROOT/scripts/timer" add_at 23:59 || fail 'wall-clock alarm creation failed'
mapfile -t alarm_files < <(grep -l ' 23:59$' "$TIMER_DIR"/* 2>/dev/null || true)
[[ "${#alarm_files[@]}" == 1 ]] || fail 'alarm creation did not add exactly one timer'
alarm_file="${alarm_files[0]}"
read -r total end ding color paused comment < "$alarm_file"
expected_delta=$((target_epoch - wall_now))
actual_delta=$((end - boot_before))
(( actual_delta >= expected_delta - 5 && actual_delta <= expected_delta + 5 )) || fail "alarm target was not converted to a boot-time deadline (actual=$actual_delta expected=$expected_delta end=$end boot=$boot_before)"
write_wall 2000000000
write_uptime "$((boot_before + 60))"
snapshot="$(timer_process_entry "$alarm_file" "$((boot_before + 60))")"
remaining="$(read_json_field remaining_seconds "$snapshot")"
(( remaining >= expected_delta - 61 && remaining <= expected_delta - 59 )) || fail 'alarm countdown changed after wall-clock jump simulation'
PATH="$work/bin:$PATH"
export PATH

# Legacy epoch records from earlier releases migrate once into boottime. Both
# active deadlines and paused markers preserve their remaining duration.
legacy_runtime="$work/legacy-runtime"
export XDG_RUNTIME_DIR="$legacy_runtime"
TIMER_DIR="$XDG_RUNTIME_DIR/timer"
IMG_PATH="$XDG_RUNTIME_DIR/desktop-shell-player"
timer_ensure_dirs
write_uptime 50000.00
wall_now="$($REAL_DATE '+%s')"
write_wall "$wall_now"
legacy_active="$TIMER_DIR/legacy-active"
legacy_paused="$TIMER_DIR/legacy-paused"
printf '3 %s 0 aabbcc 0 legacy-active\n' "$((wall_now + 120))" > "$legacy_active"
printf '10 %s 0 00aabb %s legacy-paused\n' "$((wall_now + 600))" "$((wall_now - 30))" > "$legacy_paused"
active_json="$(timer_process_entry "$legacy_active" 50000)"
paused_json="$(timer_process_entry "$legacy_paused" 50000)"
[[ -f "$TIMER_DIR/.clock-domain-v2" ]] || fail 'legacy migration did not write the clock-domain marker'
[[ "$(read_json_field remaining_seconds "$active_json")" -ge 119 && "$(read_json_field remaining_seconds "$active_json")" -le 120 ]] || fail 'legacy active remaining time was not preserved'
[[ "$(read_json_field paused "$paused_json")" == 1 && "$(read_json_field remaining_seconds "$paused_json")" == 630 ]] || fail 'legacy paused remaining time was not preserved'
IFS=' ' read -r total end ding color paused comment < "$legacy_active"
[[ "$end" -ge 50119 && "$end" -le 50120 ]] || fail 'legacy active epoch deadline was not converted to boottime'
IFS=' ' read -r total end ding color paused comment < "$legacy_paused"
[[ "$paused" == 50000 && "$end" == 50630 ]] || fail 'legacy paused epoch fields were not converted to boottime'
write_uptime 50010.00
snapshot="$(timer_process_entry "$legacy_active" 50010)"
[[ "$(read_json_field remaining_seconds "$snapshot")" -ge 109 && "$(read_json_field remaining_seconds "$snapshot")" -le 110 ]] || fail 'migrated active timer did not continue across daemon-style restart'

# If the kernel clock source is unavailable or malformed, actions fail closed;
# the daemon must not emit [] and accidentally clear active notifications.
printf 'invalid clock\n' > "$TIMER_BOOTTIME_FILE"
if timer_boottime >/dev/null 2>&1; then fail 'invalid boottime source was accepted'; fi
if "$ROOT/scripts/timer" add 1 invalid-clock >/dev/null 2>&1; then fail 'timer creation succeeded without a monotonic clock'; fi
if run_daemon > "$work/invalid-clock-daemon.out" 2> "$work/invalid-clock-daemon.err"; then
    fail 'daemon continued without a monotonic clock'
fi
[[ ! -s "$work/invalid-clock-daemon.out" ]] || fail 'daemon emitted an empty snapshot that could clear notifications without a clock'

[[ ! -s "$TIMER_TEST_DATE_LOG" ]] || fail 'ordinary countdown operations consulted the wall clock'
echo 'Timer monotonic clock, wall-clock jumps, suspend and legacy migration: OK'
