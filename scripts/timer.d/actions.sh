#!/bin/bash

timer_up()       { timer_with_lock timer_up_locked "$1" "${2:-1}"; }
timer_down()     { timer_with_lock timer_down_locked "$1" "${2:-1}"; }
timer_set_duration() { timer_with_lock timer_set_duration_locked "$1" "$2"; }
timer_delete()   { timer_with_lock timer_delete_locked "$1"; }
timer_add_at()   { timer_with_lock timer_add_at_locked "$1" "$2" "$3" "$4"; }
timer_add()      { timer_with_lock timer_add_locked "$1" "$2" "$3" "$4" "$5"; }
timer_add_scheduled() { timer_with_lock timer_add_scheduled_locked "$1" "$2" "$3" "$4" "$5" "${6:-full}" "${7:-#000000}" "${8:-#ffffff}"; }
update_color()   { timer_with_lock update_color_locked "$1" "$2" "$3" "$4"; }
set_color()      { timer_with_lock set_color_locked "$1" "$2"; }
set_comment()    { timer_with_lock set_comment_locked "$1" "$2"; }
refresh()        { timer_with_lock refresh_locked "$1"; }
refresh_add()    { timer_with_lock refresh_add_locked "$1"; }
toggle_pause()   { timer_with_lock toggle_pause_locked "$1"; }

timer_up_locked() {
    local file="$1" step="${2:-1}"
    [[ "$step" =~ ^[0-9]+$ ]] || step=1
    (( step < 1 )) && step=1
    (( step > 60 )) && step=60
    read_timer_file "$file" || return 1
    end_time=$((end_time + 60 * step))
    local now base_now
    timer_boottime_into now || return 1
    base_now=$now
    (( paused_at > 0 )) && base_now=$paused_at
    ding=$((end_time - base_now <= 0))
    total_time=$((total_time + step))
    write_timer_file "$file"
}

timer_down_locked() {
    local file="$1" step="${2:-1}"
    [[ "$step" =~ ^[0-9]+$ ]] || step=1
    (( step < 1 )) && step=1
    (( step > 60 )) && step=60
    read_timer_file "$file" || return 1
    end_time=$((end_time - 60 * step))
    total_time=$((total_time - step))
    local now base_now
    timer_boottime_into now || return 1
    base_now=$now
    (( paused_at > 0 )) && base_now=$paused_at
    if (( end_time > base_now )); then
        write_timer_file "$file"
    else
        return 0
    fi
}

# Start a fresh countdown interval while preserving the timer's cumulative
# elapsed counter. The completed/partial interval is folded into a sidecar;
# the new interval starts at zero without resetting the total session time.
timer_restart_interval_locked() {
    local file="$1" new_total="$2" base_now seconds_left interval_elapsed new_offset
    local old_total="$total_time" old_end="$end_time" old_ding="$ding"

    if (( paused_at > 0 )); then
        base_now=$paused_at
    else
        timer_boottime_into base_now || return 1
    fi

    seconds_left=$((end_time - base_now))
    interval_elapsed=$((total_time * 60 - seconds_left))
    (( interval_elapsed < 0 )) && interval_elapsed=0
    new_offset=$((timer_elapsed_offset + interval_elapsed))

    total_time=$new_total
    end_time=$((base_now + new_total * 60))
    ding=0

    if ! timer_commit_interval_transaction_locked \
        "$file" "$new_offset" "$total_time" "$end_time" "$ding" \
        "$color" "$paused_at" "$comment"; then
        # If the journal was committed but applying one of its files failed,
        # leave it in place for the next locked read to replay. Only restore
        # caller variables; never roll back a durable transaction by hand.
        total_time=$old_total
        end_time=$old_end
        ding=$old_ding
        return 1
    fi
}

# Editing duration starts a new countdown from the requested duration. Any
# elapsed time from the previous interval remains in the cumulative counter.
timer_set_duration_locked() {
    local file="$1" requested="${2:-}" new_total
    [[ "$requested" =~ ^[0-9]{1,5}$ ]] || return 1
    new_total=$((10#$requested))
    (( new_total >= 1 && new_total <= 10080 )) || return 1
    read_timer_file "$file" || return 1
    timer_restart_interval_locked "$file" "$new_total"
}

timer_delete_locked() {
    local file="$1" journal
    timer_interval_transaction_path_into journal "$file"
    rm -f -- "$file" "$TIMER_DIR/.elapsed-${file##*/}" "$journal"
}

timer_add_at_locked() {
    local target="$1" color_mode="${2:-full}" color_min="${3:-#000000}" color_max="${4:-#ffffff}"
    [[ "$target" =~ ^([01][0-9]|2[0-3]):[0-5][0-9]$ ]] || return 1

    local wall_now boot_now target_epoch delta minutes file contents
    timer_wall_now_into wall_now || return 1
    timer_boottime_into boot_now || return 1
    target_epoch=$(date -d "today $target" '+%s') || return 1
    if (( target_epoch <= wall_now )); then
        target_epoch=$(date -d "tomorrow $target" '+%s') || return 1
    fi
    delta=$((target_epoch - wall_now))
    (( delta > 0 )) || return 1
    minutes=$(( (delta + 59) / 60 ))
    file="$TIMER_DIR/${boot_now}_$RANDOM"
    contents="$minutes $((boot_now + delta)) 0 $(get_color "$color_mode" "$color_min" "$color_max") 0 $target"
    timer_create_file "$file" "$contents"
}

timer_add_locked() {
    local minutes="$1" comment="$2" color_mode="${3:-full}" color_min="${4:-#000000}" color_max="${5:-#ffffff}" now file end contents
    [[ "$minutes" =~ ^[0-9]+$ ]] || return 1
    timer_boottime_into now || return 1
    end=$((now + minutes * 60))
    file="$TIMER_DIR/${now}_$RANDOM"
    contents="$minutes $end 0 $(get_color "$color_mode" "$color_min" "$color_max") 0 $comment"
    timer_create_file "$file" "$contents"
}


timer_add_scheduled_locked() {
    local event_id="$1" occurrence="$2" minutes="$3" remaining_seconds="$4" comment="$5"
    local color_mode="${6:-full}" color_min="${7:-#000000}" color_max="${8:-#ffffff}"
    local now file contents safe_id
    [[ "$event_id" =~ ^[A-Za-z0-9_-]{1,80}$ ]] || return 2
    [[ "$occurrence" =~ ^[0-9]+$ ]] || return 2
    [[ "$minutes" =~ ^[0-9]{1,5}$ ]] || return 2
    minutes=$((10#$minutes))
    (( minutes >= 1 && minutes <= 10080 )) || return 2
    [[ "$remaining_seconds" =~ ^[0-9]{1,7}$ ]] || return 2
    remaining_seconds=$((10#$remaining_seconds))
    (( remaining_seconds >= 1 && remaining_seconds <= minutes * 60 )) || return 2
    [[ "$comment" != *$'\n'* && "$comment" != *$'\r'* && ${#comment} -le 160 ]] || return 2
    timer_boottime_into now || return 1
    safe_id="$event_id"
    file="$TIMER_DIR/scheduled_${safe_id}_${occurrence}"
    # The deterministic name is the idempotency key. If a process was
    # interrupted after publishing the timer but before committing the
    # schedule's lastRun field, the next scheduler pass reuses this record.
    [[ -f "$file" ]] && return 0
    # Keep the original interval for progress, but set the monotonic deadline
    # to the scheduled occurrence's absolute end (start + configured duration).
    contents="$minutes $((now + remaining_seconds)) 0 $(get_color "$color_mode" "$color_min" "$color_max") 0 $comment"
    timer_create_file "$file" "$contents"
}

update_color_locked() {
    local file="$1" color_mode="${2:-full}" color_min="${3:-#000000}" color_max="${4:-#ffffff}"
    read_timer_file "$file" || return 1
    color=$(get_color "$color_mode" "$color_min" "$color_max")
    write_timer_file "$file"
}

set_color_locked() {
    local file="$1" requested="${2:-}"
    requested="${requested#\#}"
    [[ "$requested" =~ ^[0-9a-fA-F]{6}$ ]] || return 1
    read_timer_file "$file" || return 1
    color="${requested,,}"
    write_timer_file "$file"
}

set_comment_locked() {
    local file="$1" new_comment="$2"
    read_timer_file "$file" || return 1
    comment="$new_comment"
    write_timer_file "$file"
}

refresh_locked() {
    local file="$1"
    read_timer_file "$file" || return 1
    timer_restart_interval_locked "$file" "$total_time"
}

refresh_add_locked() {
    local file="$1" duration old_comment
    read_timer_file "$file" || return 1
    duration="$total_time"
    old_comment="$comment"
    comment="$total_time"
    if ! timer_restart_interval_locked "$file" "$duration"; then
        comment="$old_comment"
        return 1
    fi
}

toggle_pause_locked() {
    local file="$1"
    read_timer_file "$file" || return 1
    local now
    timer_boottime_into now || return 1
    if (( paused_at == 0 )); then
        paused_at=$now
    else
        local paused_duration=$((now - paused_at))
        end_time=$((end_time + paused_duration))
        paused_at=0
    fi
    write_timer_file "$file"
}
