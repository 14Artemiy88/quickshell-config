#!/bin/bash

TIMER_SCHEDULE_FILE="$QS_DATA_DIR/timer-schedule.json"
TIMER_SCHEDULE_LOCK="$QS_STATE_DIR/timer-schedule.lock"

timer_schedule_ensure_file() {
    mkdir -p "${TIMER_SCHEDULE_FILE%/*}" "${TIMER_SCHEDULE_LOCK%/*}" || return 1
    [[ -e "$TIMER_SCHEDULE_FILE" ]] && return 0
    local temp
    temp=$(mktemp "${TIMER_SCHEDULE_FILE}.XXXXXX") || return 1
    printf '{"version":1,"events":[]}\n' > "$temp" || { rm -f -- "$temp"; return 1; }
    mv -n -- "$temp" "$TIMER_SCHEDULE_FILE" 2>/dev/null || true
    [[ -e "$temp" ]] && rm -f -- "$temp"
    jq -e 'type == "object" and .version == 1 and (.events | type == "array")' "$TIMER_SCHEDULE_FILE" >/dev/null 2>&1
}

timer_schedule_with_lock() {
    local callback="$1" fd status
    shift
    timer_schedule_ensure_file || return 1
    exec {fd}>>"$TIMER_SCHEDULE_LOCK" || return 1
    flock -x "$fd" || { exec {fd}>&-; return 1; }
    "$callback" "$@"
    status=$?
    exec {fd}>&-
    return "$status"
}

timer_schedule_atomic_write_locked() {
    local json="$1" temp
    jq -e 'type == "object" and .version == 1 and (.events | type == "array")' <<< "$json" >/dev/null 2>&1 || return 1
    temp=$(mktemp "${TIMER_SCHEDULE_FILE}.write.XXXXXX") || return 1
    if ! printf '%s\n' "$json" > "$temp"; then
        rm -f -- "$temp"
        return 1
    fi
    mv -f -- "$temp" "$TIMER_SCHEDULE_FILE"
}

timer_schedule_valid_time() {
    [[ "${1:-}" =~ ^([01][0-9]|2[0-3]):[0-5][0-9]$ ]]
}

timer_schedule_valid_duration() {
    local raw="${1:-}"
    [[ "$raw" =~ ^[0-9]{1,5}$ ]] || return 1
    local n=$((10#$raw))
    (( n >= 1 && n <= 10080 ))
}

timer_schedule_valid_message() {
    local message="${1-}"
    # The timer comment is optional. When present, it remains a single line
    # and is capped to keep schedule entries compact in the UI.
    [[ ${#message} -le 160 && "$message" != *$'\n'* && "$message" != *$'\r'* ]]
}

timer_schedule_local_timezone() {
    local timezone_path timezone_checksum
    if [[ -n "${TZ:-}" ]]; then
        printf '%s\n' "$TZ"
        return 0
    fi
    if [[ -L /etc/localtime ]]; then
        timezone_path=$(readlink -f /etc/localtime 2>/dev/null) || timezone_path=''
        if [[ "$timezone_path" == /usr/share/zoneinfo/* ]]; then
            printf '%s\n' "${timezone_path#/usr/share/zoneinfo/}"
        elif [[ -n "$timezone_path" ]]; then
            printf '%s\n' "$timezone_path"
        else
            date '+%Z%z'
        fi
        return 0
    fi
    if [[ -f /etc/localtime ]]; then
        timezone_checksum=$(cksum < /etc/localtime) || return 1
        printf 'localtime:%s\n' "$timezone_checksum"
        return 0
    fi
    date '+%Z%z'
}

timer_schedule_date_epoch() {
    local day="${1:-}" clock="${2:-}" normalized epoch round_trip
    [[ "$day" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || return 1
    timer_schedule_valid_time "$clock" || return 1
    normalized=$(date -d "$day" '+%F' 2>/dev/null) || return 1
    [[ "$normalized" == "$day" ]] || return 1
    epoch=$(date -d "$day $clock" '+%s' 2>/dev/null) || return 1
    [[ "$epoch" =~ ^[0-9]+$ ]] || return 1
    # Some date implementations normalize a nonexistent wall-clock time in a
    # DST spring-forward gap (for example 02:30 -> 03:30) instead of rejecting
    # the input. Verify the epoch maps back to the exact requested local minute
    # so timezone reconciliation never silently moves a one-time occurrence.
    round_trip=$(date -d "@$epoch" '+%F %H:%M' 2>/dev/null) || return 1
    [[ "$round_trip" == "$day $clock" ]] || return 1
    printf '%s\n' "$epoch"
}

timer_schedule_next_weekly_epoch() {
    local clock="$1" days_csv="$2" after_epoch="$3" base_day candidate_day weekday candidate_epoch offset
    timer_schedule_valid_time "$clock" || return 1
    [[ "$after_epoch" =~ ^[0-9]+$ ]] || return 1
    base_day=$(date -d "@$after_epoch" '+%F') || return 1
    for ((offset = 0; offset <= 7; offset++)); do
        candidate_day=$(date -d "$base_day +$offset day" '+%F') || return 1
        weekday=$(date -d "$candidate_day" '+%u') || return 1
        [[ ",$days_csv," == *",$weekday,"* ]] || continue
        candidate_epoch=$(timer_schedule_date_epoch "$candidate_day" "$clock") || continue
        if (( candidate_epoch > after_epoch )); then
            printf '%s\n' "$candidate_epoch"
            return 0
        fi
    done
    return 1
}

timer_schedule_add_once_locked() {
    local day="$1" clock="$2" duration="$3" message="$4" now due id json
    local color_mode="${5:-full}" color_min="${6:-#000000}" color_max="${7:-#ffffff}" local_timezone
    timer_schedule_valid_duration "$duration" || return 2
    timer_schedule_valid_message "$message" || return 2
    local_timezone=$(timer_schedule_local_timezone) || return 1
    due=$(timer_schedule_date_epoch "$day" "$clock") || return 2
    now=$(date '+%s') || return 1
    (( due > now )) || return 2
    id="$(date '+%s')-${RANDOM}-${BASHPID}"
    json=$(jq -c \
        --arg id "$id" --arg date "$day" --arg time "$clock" \
        --arg message "$message" --arg colorMode "$color_mode" --arg colorMin "$color_min" --arg colorMax "$color_max" --arg localTimezone "$local_timezone" \
        --argjson duration "$((10#$duration))" --argjson due "$due" \
        '.events += [{id:$id,enabled:true,kind:"once",date:$date,time:$time,duration:$duration,message:$message,colorMode:$colorMode,colorMin:$colorMin,colorMax:$colorMax,localTimezone:$localTimezone,nextRun:$due,lastRun:null,completed:false,missed:false}]' \
        "$TIMER_SCHEDULE_FILE") || return 1
    timer_schedule_atomic_write_locked "$json" || return 1
    printf '{"ok":true,"id":"%s","nextRun":%s}\n' "$id" "$due"
}

timer_schedule_normalize_days() {
    local input="$1" part result='' value
    [[ -n "$input" ]] || return 1
    IFS=',' read -r -a _timer_schedule_days <<< "$input"
    for part in "${_timer_schedule_days[@]}"; do
        [[ "$part" =~ ^[1-7]$ ]] || { unset _timer_schedule_days; return 1; }
        case ",$result," in *",$part,"*) ;; *) result+="${result:+,}$part" ;; esac
    done
    unset _timer_schedule_days
    [[ -n "$result" ]] || return 1
    local sorted=''
    for value in 1 2 3 4 5 6 7; do
        case ",$result," in *",$value,"*) sorted+="${sorted:+,}$value" ;; esac
    done
    printf '%s\n' "$sorted"
}

timer_schedule_add_weekly_locked() {
    local input_days="$1" clock="$2" duration="$3" message="$4" days now next id json
    local color_mode="${5:-full}" color_min="${6:-#000000}" color_max="${7:-#ffffff}" local_timezone
    timer_schedule_valid_duration "$duration" || return 2
    timer_schedule_valid_message "$message" || return 2
    local_timezone=$(timer_schedule_local_timezone) || return 1
    days=$(timer_schedule_normalize_days "$input_days") || return 2
    timer_schedule_valid_time "$clock" || return 2
    now=$(date '+%s') || return 1
    next=$(timer_schedule_next_weekly_epoch "$clock" "$days" "$now") || return 1
    id="$(date '+%s')-${RANDOM}-${BASHPID}"
    json=$(jq -c \
        --arg id "$id" --arg time "$clock" --arg days "$days" \
        --arg message "$message" --arg colorMode "$color_mode" --arg colorMin "$color_min" --arg colorMax "$color_max" --arg localTimezone "$local_timezone" \
        --argjson duration "$((10#$duration))" --argjson next "$next" \
        '.events += [{id:$id,enabled:true,kind:"weekly",weekdays:($days|split(",")|map(tonumber)),time:$time,duration:$duration,message:$message,colorMode:$colorMode,colorMin:$colorMin,colorMax:$colorMax,localTimezone:$localTimezone,nextRun:$next,lastRun:null,completed:false,missed:false}]' \
        "$TIMER_SCHEDULE_FILE") || return 1
    timer_schedule_atomic_write_locked "$json" || return 1
    printf '{"ok":true,"id":"%s","nextRun":%s}\n' "$id" "$next"
}

timer_schedule_list_locked() {
    jq -c '{version,events:(.events|sort_by(.nextRun // 9999999999))}' "$TIMER_SCHEDULE_FILE"
}

timer_schedule_delete_locked() {
    local id="$1" json count
    count=$(jq --arg id "$id" '[.events[] | select(.id == $id)] | length' "$TIMER_SCHEDULE_FILE") || return 1
    (( count == 1 )) || return 2
    json=$(jq -c --arg id "$id" '.events |= map(select(.id != $id))' "$TIMER_SCHEDULE_FILE") || return 1
    timer_schedule_atomic_write_locked "$json" || return 1
    printf '{"ok":true}\n'
}

timer_schedule_edit_once_locked() {
    local id="$1" day="$2" clock="$3" duration="$4" message="$5" now due json count
    local color_mode="${6:-full}" color_min="${7:-#000000}" color_max="${8:-#ffffff}" local_timezone
    [[ -n "$id" ]] || return 2
    count=$(jq --arg id "$id" '[.events[] | select(.id == $id)] | length' "$TIMER_SCHEDULE_FILE") || return 1
    (( count == 1 )) || return 2
    timer_schedule_valid_duration "$duration" || return 2
    timer_schedule_valid_message "$message" || return 2
    local_timezone=$(timer_schedule_local_timezone) || return 1
    due=$(timer_schedule_date_epoch "$day" "$clock") || return 2
    now=$(date '+%s') || return 1
    (( due > now )) || return 2
    json=$(jq -c \
        --arg id "$id" --arg date "$day" --arg time "$clock" \
        --arg message "$message" --arg colorMode "$color_mode" --arg colorMin "$color_min" --arg colorMax "$color_max" --arg localTimezone "$local_timezone" \
        --argjson duration "$((10#$duration))" --argjson due "$due" \
        '.events |= map(if .id == $id then .kind="once" | .date=$date | del(.weekdays) | .time=$time | .duration=$duration | .message=$message | .colorMode=$colorMode | .colorMin=$colorMin | .colorMax=$colorMax | .localTimezone=$localTimezone | .enabled=(if .completed == true then true else .enabled end) | .completed=false | .missed=false | .lastRun=null | .nextRun=$due else . end)' \
        "$TIMER_SCHEDULE_FILE") || return 1
    timer_schedule_atomic_write_locked "$json" || return 1
    printf '{"ok":true,"id":"%s","nextRun":%s}\n' "$id" "$due"
}

timer_schedule_edit_weekly_locked() {
    local id="$1" input_days="$2" clock="$3" duration="$4" message="$5" days now next json count
    local color_mode="${6:-full}" color_min="${7:-#000000}" color_max="${8:-#ffffff}" local_timezone
    [[ -n "$id" ]] || return 2
    count=$(jq --arg id "$id" '[.events[] | select(.id == $id)] | length' "$TIMER_SCHEDULE_FILE") || return 1
    (( count == 1 )) || return 2
    timer_schedule_valid_duration "$duration" || return 2
    timer_schedule_valid_message "$message" || return 2
    local_timezone=$(timer_schedule_local_timezone) || return 1
    days=$(timer_schedule_normalize_days "$input_days") || return 2
    timer_schedule_valid_time "$clock" || return 2
    now=$(date '+%s') || return 1
    next=$(timer_schedule_next_weekly_epoch "$clock" "$days" "$now") || return 1
    json=$(jq -c \
        --arg id "$id" --arg time "$clock" --arg days "$days" \
        --arg message "$message" --arg colorMode "$color_mode" --arg colorMin "$color_min" --arg colorMax "$color_max" --arg localTimezone "$local_timezone" \
        --argjson duration "$((10#$duration))" --argjson next "$next" \
        '.events |= map(if .id == $id then .kind="weekly" | del(.date) | .weekdays=($days|split(",")|map(tonumber)) | .time=$time | .duration=$duration | .message=$message | .colorMode=$colorMode | .colorMin=$colorMin | .colorMax=$colorMax | .localTimezone=$localTimezone | .enabled=(if .completed == true then true else .enabled end) | .completed=false | .missed=false | .nextRun=$next else . end)' \
        "$TIMER_SCHEDULE_FILE") || return 1
    timer_schedule_atomic_write_locked "$json" || return 1
    printf '{"ok":true,"id":"%s","nextRun":%s}\n' "$id" "$next"
}

timer_schedule_toggle_locked() {
    local id="$1" enabled="$2" json count
    [[ "$enabled" == 0 || "$enabled" == 1 ]] || return 2
    count=$(jq --arg id "$id" '[.events[] | select(.id == $id)] | length' "$TIMER_SCHEDULE_FILE") || return 1
    (( count == 1 )) || return 2
    if [[ "$enabled" == 1 ]]; then
        local completed
        completed=$(jq -r --arg id "$id" '.events[] | select(.id == $id) | .completed == true' "$TIMER_SCHEDULE_FILE") || return 1
        [[ "$completed" != true ]] || return 2
    fi
    json=$(jq -c --arg id "$id" --arg enabled "$enabled" \
        '.events |= map(if .id == $id then .enabled=($enabled == "1") else . end)' "$TIMER_SCHEDULE_FILE") || return 1
    timer_schedule_atomic_write_locked "$json" || return 1
    printf '{"ok":true}\n'
}

timer_schedule_fire_locked() {
    local id="$1" occurrence="$2" duration="$3" remaining_seconds="$4" message="$5"
    local color_mode="${6:-full}" color_min="${7:-#000000}" color_max="${8:-#ffffff}"
    timer_add_scheduled "$id" "$occurrence" "$duration" "$remaining_seconds" "$message" "$color_mode" "$color_min" "$color_max"
}

# The configured trigger is a local wall-clock time. Store the system time-zone
# identity with each event so weekly and one-time nextRun epochs can be rebuilt
# when the user changes time zone (for example, while travelling).
timer_schedule_reconcile_local_time_locked() {
    local now="$1" enabled_events="${TIMER_SCHEDULE_RECONCILE_EVENTS:-}" current_timezone event id kind next_run time date_value days_csv
    local event_timezone corrected json lookback event_duration
    [[ "$now" =~ ^[0-9]+$ ]] || return 2
    TIMER_SCHEDULE_RECONCILE_CHANGED=0
    # The caller passes the enabled-event snapshot it will also use for due
    # checks. An empty snapshot needs neither a timezone lookup nor a second
    # jq process merely to discover that there is nothing to reconcile.
    [[ -n "$enabled_events" ]] || return 0
    current_timezone=$(timer_schedule_local_timezone) || return 1

    while IFS= read -r event; do
        [[ -n "$event" ]] || continue
        id=$(jq -r '.id' <<< "$event") || continue
        kind=$(jq -r '.kind' <<< "$event") || continue
        next_run=$(jq -r '.nextRun // empty' <<< "$event") || continue
        [[ "$next_run" =~ ^[0-9]+$ ]] || continue
        event_timezone=$(jq -r '.localTimezone // empty' <<< "$event") || continue

        # Older v1 events did not store a zone. Adopt the current local zone
        # once without moving their already-computed next occurrence.
        if [[ -z "$event_timezone" ]]; then
            json=$(jq -c --arg id "$id" --arg timezone "$current_timezone" \
                '.events |= map(if .id == $id then .localTimezone=$timezone else . end)' \
                "$TIMER_SCHEDULE_FILE") || return 1
            timer_schedule_atomic_write_locked "$json" || return 1
            TIMER_SCHEDULE_RECONCILE_CHANGED=1
            continue
        fi
        [[ "$event_timezone" == "$current_timezone" ]] && continue

        time=$(jq -r '.time // empty' <<< "$event") || continue
        timer_schedule_valid_time "$time" || continue
        if [[ "$kind" == once ]]; then
            date_value=$(jq -r '.date // empty' <<< "$event") || continue
            corrected=$(timer_schedule_date_epoch "$date_value" "$time") || {
                # A one-time local time can become nonexistent after a zone
                # change (DST spring-forward). Never fire it at a different time.
                json=$(jq -c --arg id "$id" --arg timezone "$current_timezone" \
                    '.events |= map(if .id == $id then .localTimezone=$timezone | .enabled=false | .completed=true | .missed=true | .nextRun=null else . end)' \
                    "$TIMER_SCHEDULE_FILE") || return 1
                timer_schedule_atomic_write_locked "$json" || return 1
                TIMER_SCHEDULE_RECONCILE_CHANGED=1
                continue
            }
        elif [[ "$kind" == weekly ]]; then
            days_csv=$(jq -r '.weekdays | map(tostring) | join(",")' <<< "$event") || continue
            event_duration=$(jq -r '.duration // 1' <<< "$event") || continue
            [[ "$event_duration" =~ ^[0-9]+$ ]] || event_duration=1
            # Preserve the current occurrence after a time-zone change only
            # while its configured countdown window is still open.
            lookback=$((now - event_duration * 60 - 1))
            corrected=$(timer_schedule_next_weekly_epoch "$time" "$days_csv" "$lookback") || return 1
        else
            continue
        fi

        json=$(jq -c --arg id "$id" --arg timezone "$current_timezone" --argjson next "$corrected" \
            '.events |= map(if .id == $id then .localTimezone=$timezone | .nextRun=$next else . end)' \
            "$TIMER_SCHEDULE_FILE") || return 1
        timer_schedule_atomic_write_locked "$json" || return 1
        TIMER_SCHEDULE_RECONCILE_CHANGED=1
    done <<< "$enabled_events"
}

timer_schedule_tick_locked() {
    local now="$1" event id kind next_run duration message time days_csv late next_epoch json missed remaining_seconds
    local color_mode color_min color_max
    [[ "$now" =~ ^[0-9]+$ ]] || return 2
    # Read enabled records once and reuse the exact same snapshot for timezone
    # reconciliation and due-event checks. Disabled/empty schedules skip the
    # timezone resolver entirely; they cannot fire or require local-time repair.
    TIMER_SCHEDULE_RECONCILE_EVENTS=$(jq -c '.events[]? | select((.enabled | tostring) == "true")' "$TIMER_SCHEDULE_FILE") || return 1
    [[ -n "$TIMER_SCHEDULE_RECONCILE_EVENTS" ]] || return 0
    timer_schedule_reconcile_local_time_locked "$now" || return 1
    # Reconciliation can atomically update nextRun or disable a nonexistent
    # local-time occurrence. Reload only in that uncommon case; otherwise the
    # original enabled snapshot is still current and avoids another jq scan.
    if (( ${TIMER_SCHEDULE_RECONCILE_CHANGED:-0} )); then
        TIMER_SCHEDULE_RECONCILE_EVENTS=$(jq -c '.events[]? | select((.enabled | tostring) == "true")' "$TIMER_SCHEDULE_FILE") || return 1
        [[ -n "$TIMER_SCHEDULE_RECONCILE_EVENTS" ]] || return 0
    fi
    while IFS= read -r event; do
        [[ -n "$event" ]] || continue
        id=$(jq -r '.id' <<< "$event") || continue
        kind=$(jq -r '.kind' <<< "$event") || continue
        next_run=$(jq -r '.nextRun // empty' <<< "$event") || continue
        [[ "$next_run" =~ ^[0-9]+$ ]] || continue
        (( next_run <= now )) || continue
        duration=$(jq -r '.duration' <<< "$event")
        message=$(jq -r '.message' <<< "$event")
        time=$(jq -r '.time' <<< "$event")
        color_mode=$(jq -r '.colorMode // "full"' <<< "$event")
        color_min=$(jq -r '.colorMin // "#000000"' <<< "$event")
        color_max=$(jq -r '.colorMax // "#ffffff"' <<< "$event")
        late=$((now - next_run))
        remaining_seconds=$((duration * 60 - late))
        missed=false
        if (( remaining_seconds > 0 )); then
            timer_schedule_fire_locked "$id" "$next_run" "$duration" "$remaining_seconds" "$message" "$color_mode" "$color_min" "$color_max" || continue
        else
            # An event is useful only while its original countdown interval
            # remains open. Never extend the end time because the daemon woke late.
            missed=true
        fi

        if [[ "$kind" == once ]]; then
            json=$(jq -c --arg id "$id" --argjson occurrence "$next_run" --argjson missed "$missed" \
                '.events |= map(if .id == $id then .enabled=false | .completed=true | .missed=$missed | .lastRun=(if $missed then .lastRun else $occurrence end) | .nextRun=null else . end)' \
                "$TIMER_SCHEDULE_FILE") || continue
        elif [[ "$kind" == weekly ]]; then
            days_csv=$(jq -r '.weekdays | map(tostring) | join(",")' <<< "$event") || continue
            next_epoch=$(timer_schedule_next_weekly_epoch "$time" "$days_csv" "$now") || continue
            json=$(jq -c --arg id "$id" --argjson occurrence "$next_run" --argjson next "$next_epoch" --argjson missed "$missed" \
                '.events |= map(if .id == $id then .lastRun=(if $missed then .lastRun else $occurrence end) | .missed=$missed | .nextRun=$next else . end)' \
                "$TIMER_SCHEDULE_FILE") || continue
        else
            continue
        fi
        timer_schedule_atomic_write_locked "$json" || return 1
    done <<< "$TIMER_SCHEDULE_RECONCILE_EVENTS"
    TIMER_SCHEDULE_RECONCILE_EVENTS=''
}

timer_schedule_tick() {
    local now="${1:-}"
    [[ "$now" =~ ^[0-9]+$ ]] || now=$(date '+%s') || return 1
    timer_schedule_with_lock timer_schedule_tick_locked "$now"
}

timer_schedule_list() { timer_schedule_with_lock timer_schedule_list_locked; }
timer_schedule_add_once() { timer_schedule_with_lock timer_schedule_add_once_locked "$@"; }
timer_schedule_add_weekly() { timer_schedule_with_lock timer_schedule_add_weekly_locked "$@"; }
timer_schedule_edit_once() { timer_schedule_with_lock timer_schedule_edit_once_locked "$@"; }
timer_schedule_edit_weekly() { timer_schedule_with_lock timer_schedule_edit_weekly_locked "$@"; }
timer_schedule_delete() { timer_schedule_with_lock timer_schedule_delete_locked "$@"; }
timer_schedule_toggle() { timer_schedule_with_lock timer_schedule_toggle_locked "$@"; }
