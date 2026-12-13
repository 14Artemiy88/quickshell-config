#!/bin/bash

# Read, render and apply the expiration transition under the same lock used by
# UI actions. This prevents a stale daemon snapshot from overwriting a pause,
# extension, comment edit or deletion.
# Assign a timer entry's serialized JSON directly into the caller's variable.
# The daemon polls every timer each second; capturing timer_process_entry stdout
# with command substitution would fork one subshell per active timer per tick.
timer_process_entry_into() {
    local output_var="$1" status=0
    shift
    printf -v "$output_var" '%s' ''
    # JSON is assembled while the callback holds the lock. A special return
    # code reports a new expiration, so speech starts only after the lock ends.
    timer_with_lock timer_process_entry_locked "$output_var" "$1" "$2" || status=$?
    if (( status == 10 )); then
        say "$MESSAGE"
        return 0
    fi
    return "$status"
}

# Preserve the stdout-based interface for callers and existing integrations.
timer_process_entry() {
    local entry status=0
    timer_process_entry_into entry "$1" "$2" || status=$?
    [[ -n "$entry" ]] && printf '%s' "$entry"
    return "$status"
}

timer_process_entry_locked() {
    local output_var="$1" file="$2" now="$3"
    local total_time end_time ding color paused_at comment timer_elapsed_offset
    local seconds_left display_now sign timer_str time_passed comment_json file_json current_elapsed total_elapsed remaining_seconds paused_flag

    read_timer_file "$file" || return 0

    display_now=$now
    paused_flag=0
    if (( paused_at > 0 )); then
        display_now=$paused_at
        paused_flag=1
    fi

    seconds_left=$((end_time - display_now))
    remaining_seconds=$seconds_left
    (( remaining_seconds < 0 )) && remaining_seconds=0
    sign=""
    if (( total_time > 0 && seconds_left < 0 )); then
        sign=" + "
    fi

    if (( total_time > 0 && seconds_left <= 0 && ding == 0 )); then
        ding=1
        write_timer_file "$file" || return 1
        local ding_transition=1
    else
        local ding_transition=0
    fi

    [[ -z "$comment" ]] && comment="$total_time"
    timer_str="PAUSED"
    if (( paused_at == 0 )); then
        format_time_into timer_str "${seconds_left#-}"
    fi

    current_elapsed=$((total_time * 60 - seconds_left))
    (( current_elapsed < 0 )) && current_elapsed=0
    total_elapsed=$((timer_elapsed_offset + current_elapsed))
    format_time_into time_passed "$total_elapsed"
    json_escape_into comment_json "$comment"
    json_escape_into file_json "$file"
    local json_record
    printf -v json_record '{"file":"%s","comment":"%s","timer":"%s","color":"#%s","sign":"%s","time_passed":"%s","duration_minutes":%s,"remaining_seconds":%s,"paused":%s,"ding":%s}' \
        "$file_json" "$comment_json" "$timer_str" "$color" "$sign" "$time_passed" "$total_time" "$remaining_seconds" "$paused_flag" "$ding"
    printf -v "$output_var" '%s' "$json_record"
    if (( ding_transition )); then
        return 10
    fi
    return 0
}


# Build a whole timer snapshot under one shared lock per daemon tick. Every
# entry is still read afresh, and expiration transitions are committed while
# UI actions are excluded; this keeps the no-stale-snapshot guarantee while
# replacing one external `flock` process per timer with one per snapshot.
# The number of expirations is returned separately so speech only starts after
# timer_with_lock has closed its descriptor and released the lock.
timer_process_batch_locked() {
    local output_var="$1" expired_var="$2" now="$3"
    local file data status result_json expired_count=0
    local -a entries=()

    for file in "$TIMER_DIR"/*; do
        [[ -f "$file" ]] || continue
        data=''
        status=0
        timer_process_entry_locked data "$file" "$now" || status=$?
        [[ -n "$data" ]] && entries+=("$data")
        if (( status == 10 )); then
            expired_count=$((expired_count + 1))
        fi
    done

    timer_entries_to_json_into result_json "${entries[@]}"
    printf -v "$output_var" '%s' "$result_json"
    printf -v "$expired_var" '%d' "$expired_count"
}

run_daemon() {
    local now tick_payload tick_expirations i last_schedule_tick=0 timer_candidate has_timer_files
    timer_ensure_dirs || return 1

    while true; do
        # /proc/uptime provides Linux boot time: monotonic across wall-clock
        # changes and inclusive of suspend. Never fall back to epoch time,
        # because mixing clock domains would corrupt persisted deadlines.
        if ! timer_boottime_into now; then
            printf 'timer daemon: cannot read monotonic boot time from %s\n' "${TIMER_BOOTTIME_FILE:-/proc/uptime}" >&2
            return 1
        fi

        tick_payload=''
        tick_expirations=0
        # Timer records have visible (non-hidden) names; lock files, elapsed
        # metadata, transaction journals and atomic-write temps are all hidden.
        # When no record exists there is nothing to read or mutate, so avoid
        # starting `flock` on every idle one-second tick. A record atomically
        # published after this check is picked up on the next tick, matching
        # the daemon's existing one-second polling cadence.
        has_timer_files=0
        for timer_candidate in "$TIMER_DIR"/*; do
            [[ -f "$timer_candidate" ]] || continue
            has_timer_files=1
            break
        done

        if (( has_timer_files )); then
            # One lock covers the full snapshot, including expiry-state
            # updates. UI actions can therefore never be overwritten by a
            # stale scan, while flock runs once per non-empty snapshot.
            if ! timer_with_lock timer_process_batch_locked tick_payload tick_expirations "$now"; then
                tick_payload='[]'
                tick_expirations=0
            fi
        else
            # Scheduled starts are processed below, after this snapshot, and
            # therefore become visible on the following one-second tick.
            tick_payload='[]'
        fi
        [[ -n "$tick_payload" ]] || tick_payload='[]'
        printf '%s\n' "$tick_payload"

        # Scheduled starts use local wall-clock time, while running countdowns
        # above continue to use monotonic boot time. Poll the durable schedule
        # every five boot-time seconds; firing itself is idempotent by event ID
        # and occurrence timestamp.
        if (( now - last_schedule_tick >= 5 )); then
            if declare -F timer_schedule_tick >/dev/null 2>&1; then
                timer_schedule_tick || printf 'timer scheduler: schedule scan failed\n' >&2
            fi
            last_schedule_tick=$now
        fi

        # Never run the speech command while holding the shared timer lock.
        for ((i = 0; i < tick_expirations; i++)); do
            say "$MESSAGE"
        done

        sleep 1
    done
}
