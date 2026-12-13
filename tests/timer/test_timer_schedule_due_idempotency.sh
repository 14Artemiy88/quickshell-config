#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fail() { printf 'Timer schedule due/idempotency: FAIL: %s\n' "$1" >&2; exit 1; }
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export HOME="$work/home"
export XDG_CONFIG_HOME="$HOME/config"
export XDG_DATA_HOME="$HOME/share"
export XDG_STATE_HOME="$HOME/state"
export XDG_CACHE_HOME="$HOME/cache"
export XDG_RUNTIME_DIR="$work/runtime"
mkdir -p "$XDG_RUNTIME_DIR"
source "$ROOT/scripts/env"

future_day=$(date -d 'tomorrow' '+%F')
once=$($ROOT/scripts/timer-schedule add-once "$future_day" 09:30 2 'Встреча с командой' custom '#112233' '#112233')
once_id=$(jq -r '.id' <<< "$once")
now=$(date '+%s')
boot_clock_file="$work/boot-clock"
printf '12345.00 0.00\n' > "$boot_clock_file"
export TIMER_BOOTTIME_FILE="$boot_clock_file"
due=$((now - 15))
jq --arg id "$once_id" --argjson due "$due" '(.events |= map(if .id==$id then .nextRun=$due else . end))' \
    "$QS_DATA_DIR/timer-schedule.json" > "$work/store.tmp"
mv "$work/store.tmp" "$QS_DATA_DIR/timer-schedule.json"
"$ROOT/scripts/timer-schedule" tick "$now"
state=$("$ROOT/scripts/timer-schedule" list)
[[ "$(jq -r --arg id "$once_id" '.events[]|select(.id==$id)|.completed' <<< "$state")" == true ]] || fail 'one-time event was not completed'
[[ "$(jq -r --arg id "$once_id" '.events[]|select(.id==$id)|.lastRun' <<< "$state")" == "$due" ]] || fail 'lastRun timestamp mismatch'
if "$ROOT/scripts/timer-schedule" toggle "$once_id" 1 >/dev/null 2>&1; then
    fail 'completed one-time event was re-enabled instead of requiring a new event'
fi
reactivated_day=$(date -d 'tomorrow +4 day' '+%F')
reactivated=$($ROOT/scripts/timer-schedule edit-once "$once_id" "$reactivated_day" 11:30 2 'Встреча перенесена повторно')
[[ "$(jq -r '.id' <<< "$reactivated")" == "$once_id" ]] || fail 'editing a completed event changed its ID'
state=$($ROOT/scripts/timer-schedule list)
[[ "$(jq -r --arg id "$once_id" '.events[]|select(.id==$id)|.completed' <<< "$state")" == false ]] || fail 'editing a completed event did not clear completion state'
[[ "$(jq -r --arg id "$once_id" '.events[]|select(.id==$id)|.enabled' <<< "$state")" == true ]] || fail 'editing a completed event did not reactivate it'
[[ "$(jq -r --arg id "$once_id" '.events[]|select(.id==$id)|.lastRun' <<< "$state")" == null ]] || fail 'editing a completed one-time event retained stale lastRun'
mapfile -t timer_files < <(find "$XDG_RUNTIME_DIR/timer" -maxdepth 1 -type f -name 'scheduled_*' -printf '%f\n' | sort)
[[ "${#timer_files[@]}" == 1 ]] || fail 'due event did not create exactly one regular timer'
record=$(cat "$XDG_RUNTIME_DIR/timer/${timer_files[0]}")
[[ "$record" == '2 12450 '* ]] || fail 'scheduled timer did not start with 105 seconds remaining while retaining its two-minute interval'
[[ "$record" == *'Встреча с командой' ]] || fail 'scheduled timer message was not applied'
[[ "$record" == *' 112233 0 Встреча с командой' ]] || fail 'scheduled timer did not use the saved Timer color range'
"$ROOT/scripts/timer-schedule" tick "$now"
[[ "$(find "$XDG_RUNTIME_DIR/timer" -maxdepth 1 -type f -name 'scheduled_*' | wc -l | tr -d ' ')" == 1 ]] || fail 'repeated tick created a duplicate timer'

# A late start consumes the configured countdown interval instead of
# extending its end. A 09:30 + 30-minute event observed at 09:45 starts with
# 15 minutes remaining while retaining a 30-minute progress interval.
catchup_once=$($ROOT/scripts/timer-schedule add-once "$future_day" 09:30 30 'Оставшееся время')
catchup_once_id=$(jq -r '.id' <<< "$catchup_once")
catchup_once_due=$((now - 900))
jq --arg id "$catchup_once_id" --argjson due "$catchup_once_due" '.events |= map(if .id==$id then .nextRun=$due else . end)' \
    "$QS_DATA_DIR/timer-schedule.json" > "$work/store.tmp"
mv "$work/store.tmp" "$QS_DATA_DIR/timer-schedule.json"
"$ROOT/scripts/timer-schedule" tick "$now"
catchup_record="$XDG_RUNTIME_DIR/timer/scheduled_${catchup_once_id}_${catchup_once_due}"
[[ -f "$catchup_record" ]] || fail 'one-time event 15 minutes late did not start inside its 30-minute interval'
[[ "$(cat "$catchup_record")" == '30 13245 '* ]] || fail 'late one-time timer did not keep a 30-minute interval with 900 seconds remaining'

# The exact scheduled end is exclusive: an event observed at start+duration
# has no remaining countdown and must be marked missed, not started at zero.
end_once=$($ROOT/scripts/timer-schedule add-once "$future_day" 10:00 30 'Ровно окончание')
end_once_id=$(jq -r '.id' <<< "$end_once")
end_once_due=$((now - 1800))
jq --arg id "$end_once_id" --argjson due "$end_once_due" '.events |= map(if .id==$id then .nextRun=$due else . end)' \
    "$QS_DATA_DIR/timer-schedule.json" > "$work/store.tmp"
mv "$work/store.tmp" "$QS_DATA_DIR/timer-schedule.json"
"$ROOT/scripts/timer-schedule" tick "$now"
end_once_state=$("$ROOT/scripts/timer-schedule" list)
[[ "$(jq -r --arg id "$end_once_id" '.events[]|select(.id==$id)|.missed' <<< "$end_once_state")" == true ]] || fail 'one-time event at its exact end was not marked missed'
[[ ! -e "$XDG_RUNTIME_DIR/timer/scheduled_${end_once_id}_${end_once_due}" ]] || fail 'one-time event at its exact end created an empty timer'

# One second before the scheduled end is still useful and must keep that exact
# one-second deadline rather than rounding up to a whole minute.
last_second_once=$($ROOT/scripts/timer-schedule add-once "$future_day" 09:30 30 'Последняя секунда')
last_second_id=$(jq -r '.id' <<< "$last_second_once")
last_second_due=$((now - 1799))
jq --arg id "$last_second_id" --argjson due "$last_second_due" '.events |= map(if .id==$id then .nextRun=$due else . end)' \
    "$QS_DATA_DIR/timer-schedule.json" > "$work/store.tmp"
mv "$work/store.tmp" "$QS_DATA_DIR/timer-schedule.json"
"$ROOT/scripts/timer-schedule" tick "$now"
[[ "$(cat "$XDG_RUNTIME_DIR/timer/scheduled_${last_second_id}_${last_second_due}")" == '30 12346 '* ]] || fail 'one-time event one second before its end did not keep a one-second countdown'

# Weekly events use the same duration window: a 10-minute event observed 301
# seconds late starts with 299 seconds remaining, while one observed 601
# seconds late (one second beyond its end) is skipped.
edge_weekly_late=$($ROOT/scripts/timer-schedule add-weekly 1,2,3,4,5,6,7 09:32 10 'Повтор с остатком')
edge_weekly_late_id=$(jq -r '.id' <<< "$edge_weekly_late")
edge_weekly_late_due=$((now - 301))
jq --arg id "$edge_weekly_late_id" --argjson due "$edge_weekly_late_due" '.events |= map(if .id==$id then .nextRun=$due else . end)' \
    "$QS_DATA_DIR/timer-schedule.json" > "$work/store.tmp"
mv "$work/store.tmp" "$QS_DATA_DIR/timer-schedule.json"
"$ROOT/scripts/timer-schedule" tick "$now"
edge_weekly_state=$("$ROOT/scripts/timer-schedule" list)
[[ "$(jq -r --arg id "$edge_weekly_late_id" '.events[]|select(.id==$id)|.missed' <<< "$edge_weekly_state")" == false ]] || fail 'weekly event inside its duration window was marked missed'
[[ "$(jq -r --arg id "$edge_weekly_late_id" '.events[]|select(.id==$id)|.nextRun' <<< "$edge_weekly_state")" -gt "$now" ]] || fail 'weekly event did not retain its next selected weekday'
[[ "$(cat "$XDG_RUNTIME_DIR/timer/scheduled_${edge_weekly_late_id}_${edge_weekly_late_due}")" == '10 12644 '* ]] || fail 'weekly late timer did not keep its 299-second remaining deadline'

edge_weekly_past=$($ROOT/scripts/timer-schedule add-weekly 1,2,3,4,5,6,7 09:33 10 'Повтор после срока')
edge_weekly_past_id=$(jq -r '.id' <<< "$edge_weekly_past")
edge_weekly_past_due=$((now - 601))
jq --arg id "$edge_weekly_past_id" --argjson due "$edge_weekly_past_due" '.events |= map(if .id==$id then .nextRun=$due else . end)' \
    "$QS_DATA_DIR/timer-schedule.json" > "$work/store.tmp"
mv "$work/store.tmp" "$QS_DATA_DIR/timer-schedule.json"
"$ROOT/scripts/timer-schedule" tick "$now"
edge_weekly_past_state=$("$ROOT/scripts/timer-schedule" list)
[[ "$(jq -r --arg id "$edge_weekly_past_id" '.events[]|select(.id==$id)|.missed' <<< "$edge_weekly_past_state")" == true ]] || fail 'weekly event past its configured end was not marked missed'
[[ "$(jq -r --arg id "$edge_weekly_past_id" '.events[]|select(.id==$id)|.nextRun' <<< "$edge_weekly_past_state")" -gt "$now" ]] || fail 'weekly event past its end was not moved to the next selected day'
[[ ! -e "$XDG_RUNTIME_DIR/timer/scheduled_${edge_weekly_past_id}_${edge_weekly_past_due}" ]] || fail 'weekly event past its end unexpectedly started a timer'

weekly=$($ROOT/scripts/timer-schedule add-weekly 1,2,3,4,5,6,7 11:15 3 'Проверка повтора')
weekly_id=$(jq -r '.id' <<< "$weekly")
weekly_due=$((now - 20))
jq --arg id "$weekly_id" --argjson due "$weekly_due" '(.events |= map(if .id==$id then .nextRun=$due else . end))' \
    "$QS_DATA_DIR/timer-schedule.json" > "$work/store.tmp"
mv "$work/store.tmp" "$QS_DATA_DIR/timer-schedule.json"
"$ROOT/scripts/timer-schedule" tick "$now"
state=$("$ROOT/scripts/timer-schedule" list)
next=$(jq -r --arg id "$weekly_id" '.events[]|select(.id==$id)|.nextRun' <<< "$state")
last=$(jq -r --arg id "$weekly_id" '.events[]|select(.id==$id)|.lastRun' <<< "$state")
(( next > now )) || fail 'weekly event did not move to a future occurrence'
[[ "$last" == "$weekly_due" ]] || fail 'weekly occurrence was not recorded'
[[ "$(find "$XDG_RUNTIME_DIR/timer" -maxdepth 1 -type f -name 'scheduled_*' | wc -l | tr -d ' ')" == 5 ]] || fail 'weekly event did not create exactly one timer'

# A blank optional comment must still produce a regular countdown timer.
blank=$($ROOT/scripts/timer-schedule add-once "$future_day" 13:00 1 '')
blank_id=$(jq -r '.id' <<< "$blank")
blank_due=$((now - 10))
jq --arg id "$blank_id" --argjson due "$blank_due" '(.events |= map(if .id==$id then .nextRun=$due else . end))' \
    "$QS_DATA_DIR/timer-schedule.json" > "$work/store.tmp"
mv "$work/store.tmp" "$QS_DATA_DIR/timer-schedule.json"
"$ROOT/scripts/timer-schedule" tick "$now"
[[ -f "$XDG_RUNTIME_DIR/timer/scheduled_${blank_id}_${blank_due}" ]] || fail 'blank-message event did not create a normal timer'
[[ "$(cat "$XDG_RUNTIME_DIR/timer/scheduled_${blank_id}_${blank_due}")" == '1 '* ]] || fail 'blank-message scheduled timer duration is incorrect'

late=$($ROOT/scripts/timer-schedule add-once "$future_day" 12:00 3 'Пропущено')
late_id=$(jq -r '.id' <<< "$late")
late_due=$((now - 900))
jq --arg id "$late_id" --argjson due "$late_due" '(.events |= map(if .id==$id then .nextRun=$due else . end))' \
    "$QS_DATA_DIR/timer-schedule.json" > "$work/store.tmp"
mv "$work/store.tmp" "$QS_DATA_DIR/timer-schedule.json"
"$ROOT/scripts/timer-schedule" tick "$now"
state=$("$ROOT/scripts/timer-schedule" list)
[[ "$(jq -r --arg id "$late_id" '.events[]|select(.id==$id)|.missed' <<< "$state")" == true ]] || fail 'stale one-time occurrence was not marked missed'
[[ "$(find "$XDG_RUNTIME_DIR/timer" -maxdepth 1 -type f -name 'scheduled_*' | wc -l | tr -d ' ')" == 6 ]] || fail 'stale event unexpectedly started a timer'

# Exercise the production long-running Timer daemon rather than only the
# explicit tick command. The module runtime is a background service even when
# its visual Bottom widget is hidden. Restore the real boot clock first.
unset TIMER_BOOTTIME_FILE
daemon_event=$($ROOT/scripts/timer-schedule add-once "$future_day" 18:00 4 'Daemon schedule integration')
daemon_id=$(jq -r '.id' <<< "$daemon_event")
daemon_due=$((now + 3))
jq --arg id "$daemon_id" --argjson due "$daemon_due" '(.events |= map(if .id==$id then .nextRun=$due else . end))' \
    "$QS_DATA_DIR/timer-schedule.json" > "$work/store.tmp"
mv "$work/store.tmp" "$QS_DATA_DIR/timer-schedule.json"
daemon_output="$work/timer-daemon.out"
"$ROOT/scripts/timer" >"$daemon_output" 2>"$work/timer-daemon.err" &
daemon_pid=$!
for ((attempt = 0; attempt < 90; ++attempt)); do
    [[ -f "$XDG_RUNTIME_DIR/timer/scheduled_${daemon_id}_${daemon_due}" ]] && break
    kill -0 "$daemon_pid" 2>/dev/null || { cat "$work/timer-daemon.err" >&2; fail 'Timer daemon exited before executing schedule'; }
    sleep 0.1
done
kill -TERM "$daemon_pid" 2>/dev/null || true
wait "$daemon_pid" 2>/dev/null || true
[[ -f "$XDG_RUNTIME_DIR/timer/scheduled_${daemon_id}_${daemon_due}" ]] || fail 'Timer daemon did not execute a due schedule event'
[[ "$(cat "$XDG_RUNTIME_DIR/timer/scheduled_${daemon_id}_${daemon_due}")" == '4 '*"Daemon schedule integration" ]] || fail 'daemon-created timer record does not match the scheduled event'

printf 'Timer scheduled firing, normal timer integration, remaining-duration catch-up, missed-end policy, and daemon idempotency: OK\n'
