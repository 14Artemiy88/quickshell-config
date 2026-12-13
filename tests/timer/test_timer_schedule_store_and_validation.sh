#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fail() { printf 'Timer schedule store/validation: FAIL: %s\n' "$1" >&2; exit 1; }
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

expect_rejected() {
    local description="$1"; shift
    if "$ROOT/scripts/timer-schedule" "$@" >/dev/null 2>&1; then fail "accepted invalid $description"; fi
}

initial=$("$ROOT/scripts/timer-schedule" list)
[[ "$(jq -r '.version' <<< "$initial")" == 1 ]] || fail 'schedule store version missing'
[[ "$(jq '.events | length' <<< "$initial")" == 0 ]] || fail 'new schedule store is not empty'

future_day=$(date -d 'tomorrow' '+%F')
once_result=$("$ROOT/scripts/timer-schedule" add-once "$future_day" 09:30 30 'Важная встреча')
once_id=$(jq -r '.id' <<< "$once_result")
[[ -n "$once_id" && "$once_id" != null ]] || fail 'one-time event did not return an ID'

weekly_result=$("$ROOT/scripts/timer-schedule" add-weekly 5,1,3,1 10:45 45 'Обед')
weekly_id=$(jq -r '.id' <<< "$weekly_result")
[[ -n "$weekly_id" && "$weekly_id" != null ]] || fail 'weekly event did not return an ID'
state=$("$ROOT/scripts/timer-schedule" list)
[[ "$(jq '.events | length' <<< "$state")" == 2 ]] || fail 'event creation count mismatch'
[[ "$(jq -r --arg id "$weekly_id" '.events[] | select(.id==$id) | (.weekdays|join(","))' <<< "$state")" == '1,3,5' ]] || fail 'weekly days were not normalized'
[[ "$(jq -r --arg id "$once_id" '.events[] | select(.id==$id) | .message' <<< "$state")" == 'Важная встреча' ]] || fail 'message was not preserved'

# Editing keeps a stable event identity so occurrence de-duplication remains
# tied to the same schedule entry instead of creating a second event.
edited_day=$(date -d 'tomorrow +2 day' '+%F')
edit_once_result=$("$ROOT/scripts/timer-schedule" edit-once "$once_id" "$edited_day" 12:15 35 'Встреча перенесена')
[[ "$(jq -r '.id' <<< "$edit_once_result")" == "$once_id" ]] || fail 'one-time edit changed the event ID'
state=$("$ROOT/scripts/timer-schedule" list)
[[ "$(jq -r --arg id "$once_id" '.events[] | select(.id==$id) | [.kind,.date,.time,(.duration|tostring),.message] | join("|")' <<< "$state")" == "once|$edited_day|12:15|35|Встреча перенесена" ]] || fail 'one-time edit did not update all event fields'
expect_rejected 'invalid one-time edit' edit-once "$once_id" 2026-02-30 12:15 35 Broken
[[ "$("$ROOT/scripts/timer-schedule" list | jq -r --arg id "$once_id" '.events[] | select(.id==$id) | .date')" == "$edited_day" ]] || fail 'rejected one-time edit partially changed the existing event'

edit_weekly_result=$("$ROOT/scripts/timer-schedule" edit-weekly "$once_id" 2,4,6 13:20 40 'Перенесённая встреча')
[[ "$(jq -r '.id' <<< "$edit_weekly_result")" == "$once_id" ]] || fail 'weekly edit changed the event ID'
state=$("$ROOT/scripts/timer-schedule" list)
[[ "$(jq -r --arg id "$once_id" '.events[] | select(.id==$id) | [.kind,(.weekdays|join(",")),.time,(.duration|tostring),.message] | join("|")' <<< "$state")" == 'weekly|2,4,6|13:20|40|Перенесённая встреча' ]] || fail 'one-time to weekly edit did not convert the event'

expect_rejected 'impossible date' add-once 2026-02-30 09:30 30 Bad
expect_rejected 'invalid time' add-once "$future_day" 24:00 30 Bad
expect_rejected 'zero duration' add-once "$future_day" 09:30 0 Bad
expect_rejected 'oversized duration' add-once "$future_day" 09:30 10081 Bad
empty_once_result=$("$ROOT/scripts/timer-schedule" add-once "$(date -d 'tomorrow +1 day' '+%F')" 09:30 30 '')
empty_once_id=$(jq -r '.id' <<< "$empty_once_result")
[[ -n "$empty_once_id" && "$empty_once_id" != null ]] || fail 'empty one-time message was not accepted'
empty_weekly_result=$("$ROOT/scripts/timer-schedule" add-weekly 2,4 11:15 20 '')
empty_weekly_id=$(jq -r '.id' <<< "$empty_weekly_result")
[[ -n "$empty_weekly_id" && "$empty_weekly_id" != null ]] || fail 'empty weekly message was not accepted'
[[ "$("$ROOT/scripts/timer-schedule" list | jq -r --arg id "$empty_once_id" '.events[] | select(.id==$id) | .message')" == '' ]] || fail 'empty one-time message was not persisted as empty'
[[ "$("$ROOT/scripts/timer-schedule" list | jq -r --arg id "$empty_weekly_id" '.events[] | select(.id==$id) | .message')" == '' ]] || fail 'empty weekly message was not persisted as empty'
expect_rejected 'invalid weekday' add-weekly 0,8 09:30 30 Bad
expect_rejected 'empty weekdays' add-weekly '' 09:30 30 Bad
expect_rejected 'multiline message' add-weekly 1 09:30 30 $'line1\nline2'
expect_rejected 'oversized message' add-weekly 1 09:30 30 "$(printf '%161s' '')"

"$ROOT/scripts/timer-schedule" toggle "$weekly_id" 0 >/dev/null
[[ "$("$ROOT/scripts/timer-schedule" list | jq -r --arg id "$weekly_id" '.events[] | select(.id==$id) | .enabled')" == false ]] || fail 'disable operation did not persist'
edit_weekly_result=$("$ROOT/scripts/timer-schedule" edit-weekly "$weekly_id" 1,5 14:10 50 'Обед изменён')
[[ "$(jq -r '.id' <<< "$edit_weekly_result")" == "$weekly_id" ]] || fail 'editing a paused event changed its ID'
[[ "$("$ROOT/scripts/timer-schedule" list | jq -r --arg id "$weekly_id" '.events[] | select(.id==$id) | .enabled')" == false ]] || fail 'editing a paused event unexpectedly enabled it'
[[ "$("$ROOT/scripts/timer-schedule" list | jq -r --arg id "$weekly_id" '.events[] | select(.id==$id) | .message')" == 'Обед изменён' ]] || fail 'weekly edit did not update its message'
"$ROOT/scripts/timer-schedule" toggle "$weekly_id" 1 >/dev/null
[[ "$("$ROOT/scripts/timer-schedule" list | jq -r --arg id "$weekly_id" '.events[] | select(.id==$id) | .enabled')" == true ]] || fail 'enable operation did not persist'
edit_once_result=$("$ROOT/scripts/timer-schedule" edit-once "$weekly_id" "$(date -d 'tomorrow +3 day' '+%F')" 15:45 25 '')
[[ "$(jq -r '.id' <<< "$edit_once_result")" == "$weekly_id" ]] || fail 'weekly to one-time edit changed the event ID'
[[ "$("$ROOT/scripts/timer-schedule" list | jq -r --arg id "$weekly_id" '.events[] | select(.id==$id) | [.kind,.message] | join("|")')" == 'once|' ]] || fail 'weekly to one-time edit did not clear weekly fields and accept empty message'
"$ROOT/scripts/timer-schedule" delete "$weekly_id" >/dev/null
[[ "$("$ROOT/scripts/timer-schedule" list | jq '.events | length')" == 3 ]] || fail 'delete operation did not remove event'
[[ -f "$QS_DATA_DIR/timer-schedule.json" ]] || fail 'schedule is not stored in persistent data directory'
[[ ! -f "$QS_CONFIG_DIR/settings.json" || "$(jq 'has("timerSchedule")' "$QS_CONFIG_DIR/settings.json" 2>/dev/null || echo false)" == false ]] || fail 'schedule was written into profile/settings data'

# Existing v1 schedules created before local-timezone metadata was introduced
# must be adopted without moving their already-computed next occurrence.
legacy_day=$(date -d 'tomorrow +4 day' '+%F')
legacy_result=$("$ROOT/scripts/timer-schedule" add-once "$legacy_day" 10:15 15 'Legacy zone metadata')
legacy_id=$(jq -r '.id' <<< "$legacy_result")
legacy_epoch=$(jq -r '.nextRun' <<< "$legacy_result")
jq --arg id "$legacy_id" '.events |= map(if .id==$id then del(.localTimezone) else . end)' \
    "$QS_DATA_DIR/timer-schedule.json" > "$work/store.tmp"
mv "$work/store.tmp" "$QS_DATA_DIR/timer-schedule.json"
"$ROOT/scripts/timer-schedule" tick "$(date '+%s')"
legacy_state=$("$ROOT/scripts/timer-schedule" list)
[[ "$(jq -r --arg id "$legacy_id" '.events[] | select(.id==$id) | .nextRun' <<< "$legacy_state")" == "$legacy_epoch" ]] || fail 'legacy schedule adoption unexpectedly moved its next occurrence'
[[ -n "$(jq -r --arg id "$legacy_id" '.events[] | select(.id==$id) | .localTimezone' <<< "$legacy_state")" ]] || fail 'legacy schedule did not adopt the current local timezone'

# The local system may be a minimal image without IANA zoneinfo files. Run the
# cross-zone and DST checks where these standard test zones are available.
if [[ -e /usr/share/zoneinfo/America/New_York && -e /usr/share/zoneinfo/Europe/Berlin ]]; then
    # Schedule entries are local wall-clock events. A system time-zone change must
    # recompute their next epoch instead of shifting their displayed/fire time.
    timezone_day=$(TZ=America/New_York date -d 'tomorrow +3 day' '+%F')
    timezone_once=$(TZ=America/New_York "$ROOT/scripts/timer-schedule" add-once "$timezone_day" 09:30 20 'Timezone once')
    timezone_once_id=$(jq -r '.id' <<< "$timezone_once")
    old_once_epoch=$(jq -r '.nextRun' <<< "$timezone_once")
    [[ "$(jq -r --arg id "$timezone_once_id" '.events[] | select(.id==$id) | .localTimezone' "$QS_DATA_DIR/timer-schedule.json")" == America/New_York ]] || fail 'one-time event did not record its local timezone'
    TZ=Europe/Berlin "$ROOT/scripts/timer-schedule" tick "$(date '+%s')"
    new_once_epoch=$("$ROOT/scripts/timer-schedule" list | jq -r --arg id "$timezone_once_id" '.events[] | select(.id==$id) | .nextRun')
    [[ "$new_once_epoch" != "$old_once_epoch" ]] || fail 'one-time event nextRun was not recalculated after a time-zone change'
    [[ "$(TZ=Europe/Berlin date -d "@$new_once_epoch" '+%F %H:%M')" == "$timezone_day 09:30" ]] || fail 'one-time event did not retain its local date/time after a time-zone change'
    [[ "$("$ROOT/scripts/timer-schedule" list | jq -r --arg id "$timezone_once_id" '.events[] | select(.id==$id) | .localTimezone')" == Europe/Berlin ]] || fail 'one-time event did not adopt the new local timezone'
    
    timezone_weekly=$(TZ=America/New_York "$ROOT/scripts/timer-schedule" add-weekly 1,2,3,4,5,6,7 09:30 15 'Timezone weekly')
    timezone_weekly_id=$(jq -r '.id' <<< "$timezone_weekly")
    old_weekly_epoch=$(jq -r '.nextRun' <<< "$timezone_weekly")
    TZ=Europe/Berlin "$ROOT/scripts/timer-schedule" tick "$(date '+%s')"
    new_weekly_epoch=$("$ROOT/scripts/timer-schedule" list | jq -r --arg id "$timezone_weekly_id" '.events[] | select(.id==$id) | .nextRun')
    [[ "$new_weekly_epoch" != "$old_weekly_epoch" ]] || fail 'weekly event nextRun was not recalculated after a time-zone change'
    [[ "$(TZ=Europe/Berlin date -d "@$new_weekly_epoch" '+%H:%M')" == 09:30 ]] || fail 'weekly event did not retain its local time after a time-zone change'
    [[ "$("$ROOT/scripts/timer-schedule" list | jq -r --arg id "$timezone_weekly_id" '.events[] | select(.id==$id) | .localTimezone')" == Europe/Berlin ]] || fail 'weekly event did not adopt the new local timezone'

    # A one-time event moved into a time zone where its selected local time
    # does not exist on that date is marked missed instead of fired late.
    # Simulate date implementations that normalize the nonexistent minute to
    # the first valid minute after the DST gap instead of rejecting the parse.
    source "$ROOT/scripts/timer.d/schedule.sh"
    real_date=$(command -v date)
    normalized_date_dir="$work/date-normalization-shim"
    mkdir -p "$normalized_date_dir"
    cat > "$normalized_date_dir/date" <<EOF
#!/bin/bash
if [[ "\${TZ:-}" == America/New_York && "\${1:-}" == -d && "\${2:-}" == '2027-03-14 02:30' && "\${3:-}" == +%s ]]; then
    exec "$real_date" -d '2027-03-14 03:30' '+%s'
fi
exec "$real_date" "\$@"
EOF
    chmod +x "$normalized_date_dir/date"
    normalized_gap_epoch=$(PATH="$normalized_date_dir:$PATH" TZ=America/New_York date -d '2027-03-14 02:30' '+%s') || fail 'date normalization fixture did not produce an epoch'
    normalized_0330_epoch=$(PATH="$normalized_date_dir:$PATH" TZ=America/New_York date -d '2027-03-14 03:30' '+%s') || fail 'date normalization fixture could not resolve the post-gap time'
    [[ "$normalized_gap_epoch" == "$normalized_0330_epoch" ]] || fail 'date normalization fixture did not model 02:30 -> 03:30'
    if PATH="$normalized_date_dir:$PATH" TZ=America/New_York timer_schedule_date_epoch 2027-03-14 02:30 >/dev/null 2>&1; then
        fail 'DST gap normalization was accepted instead of rejected by wall-clock round-trip'
    fi
    normalized_valid=$(PATH="$normalized_date_dir:$PATH" TZ=America/New_York timer_schedule_date_epoch 2027-03-14 03:30) || fail 'valid post-DST wall-clock time was rejected'
    [[ "$normalized_valid" =~ ^[0-9]+$ ]] || fail 'valid post-DST wall-clock time did not produce an epoch'

    dst_gap=$(TZ=UTC "$ROOT/scripts/timer-schedule" add-once 2027-03-14 02:30 10 'DST gap')
    dst_gap_id=$(jq -r '.id' <<< "$dst_gap")
    PATH="$normalized_date_dir:$PATH" TZ=America/New_York "$ROOT/scripts/timer-schedule" tick "$(date '+%s')"
    dst_gap_state=$("$ROOT/scripts/timer-schedule" list)
    [[ "$(jq -r --arg id "$dst_gap_id" '.events[] | select(.id==$id) | [.enabled,.completed,.missed] | join("|")' <<< "$dst_gap_state")" == 'false|true|true' ]] || fail 'nonexistent local one-time occurrence was not marked missed after a zone change'
    [[ "$(jq -r --arg id "$dst_gap_id" '.events[] | select(.id==$id) | .nextRun == null' <<< "$dst_gap_state")" == true ]] || fail 'nonexistent local one-time occurrence kept a scheduled epoch'

    # Spring-forward gaps have no corresponding wall-clock epoch and must be
    # rejected rather than silently normalized to a different local time.
    source "$ROOT/scripts/timer.d/schedule.sh"
    if [[ -e /usr/share/zoneinfo/America/New_York ]]; then
        if TZ=America/New_York timer_schedule_date_epoch 2027-03-14 02:30 >/dev/null 2>&1; then
            fail 'nonexistent DST spring-forward time was accepted'
        fi

        # Simulate date implementations that normalize a nonexistent local
        # minute to the first valid minute after the DST gap instead of failing
        # the initial parse. The epoch round-trip must still reject the change.
        real_date=$(command -v date)
        normalized_date_dir="$work/date-normalization-shim"
        mkdir -p "$normalized_date_dir"
        cat > "$normalized_date_dir/date" <<EOF
#!/bin/bash
if [[ "\${TZ:-}" == America/New_York && "\${1:-}" == -d && "\${2:-}" == '2027-03-14 02:30' && "\${3:-}" == +%s ]]; then
    exec "$real_date" -d '2027-03-14 03:30' '+%s'
fi
exec "$real_date" "\$@"
EOF
        chmod +x "$normalized_date_dir/date"
        normalized_gap_epoch=$(PATH="$normalized_date_dir:$PATH" TZ=America/New_York date -d '2027-03-14 02:30' '+%s') || fail 'date normalization fixture did not produce an epoch'
        normalized_0330_epoch=$(PATH="$normalized_date_dir:$PATH" TZ=America/New_York date -d '2027-03-14 03:30' '+%s') || fail 'date normalization fixture could not resolve the post-gap time'
        [[ "$normalized_gap_epoch" == "$normalized_0330_epoch" ]] || fail 'date normalization fixture did not model 02:30 -> 03:30'
        if PATH="$normalized_date_dir:$PATH" TZ=America/New_York timer_schedule_date_epoch 2027-03-14 02:30 >/dev/null 2>&1; then
            fail 'DST gap normalization was accepted instead of rejected by wall-clock round-trip'
        fi
        normalized_valid=$(PATH="$normalized_date_dir:$PATH" TZ=America/New_York timer_schedule_date_epoch 2027-03-14 03:30) || fail 'valid post-DST wall-clock time was rejected'
        [[ "$normalized_valid" =~ ^[0-9]+$ ]] || fail 'valid post-DST wall-clock time did not produce an epoch'
    fi
else
    printf 'Timer schedule timezone/DST checks: SKIP (zoneinfo database unavailable)\n'
fi

printf 'Timer schedule store, CRUD, timezone changes, recurrence normalization, DST gap, and validation: OK\n'
