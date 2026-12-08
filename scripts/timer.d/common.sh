#!/bin/bash

TIMER_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/timer"
IMG_PATH="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/desktop-shell-player"
MESSAGE="динь-динь"

timer_ensure_dirs() {
    [[ -d "$IMG_PATH" ]] || mkdir -p "$IMG_PATH"
    [[ -d "$TIMER_DIR" ]] || mkdir -p "$TIMER_DIR"
}

# Timer countdown deadlines use Linux boot time rather than wall-clock epoch.
# /proc/uptime advances monotonically and includes time spent in suspend, so
# manual clock/NTP changes cannot stretch or shorten a running countdown.
# TIMER_BOOTTIME_FILE is injectable for deterministic tests; production uses
# the kernel-provided /proc/uptime source.
timer_boottime_into() {
    local output_var="$1" uptime_value clock_file="${TIMER_BOOTTIME_FILE:-/proc/uptime}"
    [[ -r "$clock_file" ]] || return 1
    IFS=' ' read -r uptime_value _ < "$clock_file" || return 1
    [[ "$uptime_value" =~ ^([0-9]+)(\.[0-9]+)?$ ]] || return 1
    printf -v "$output_var" '%s' "${BASH_REMATCH[1]}"
}

timer_boottime() {
    local value
    timer_boottime_into value || return 1
    printf '%s\n' "$value"
}

# Wall time is used only to resolve a user-entered local alarm target and to
# migrate timer files written by versions that stored epoch deadlines.
timer_wall_now_into() {
    local output_var="$1" value="${EPOCHSECONDS:-}" test_clock_file="${TIMER_TEST_WALL_NOW_FILE:-}"
    if [[ -n "$test_clock_file" ]]; then
        [[ -r "$test_clock_file" ]] || return 1
        IFS= read -r value < "$test_clock_file" || return 1
    elif [[ ! "$value" =~ ^[0-9]+$ ]]; then
        value=$(date '+%s') || return 1
    fi
    [[ "$value" =~ ^[0-9]+$ ]] || return 1
    printf -v "$output_var" '%s' "$value"
}

# The clock-domain marker makes migration a one-time operation for the whole
# runtime timer directory. This function is called only from transactions
# already protected by .state.lock (read_timer_file/timer_create_file).
timer_ensure_clock_domain_locked() {
    local marker="$TIMER_DIR/.clock-domain-v2"
    [[ -f "$marker" ]] && return 0

    local boot_now wall_now file old_total old_end old_ding old_color old_paused old_comment
    local has_legacy=0 remaining new_end new_paused temp
    timer_boottime_into boot_now || return 1

    # Previous releases stored Unix epoch deadlines. A monotonic deadline on a
    # normal Linux uptime is far below this boundary; avoid consulting wall
    # time at all when every existing record is already in the new domain.
    if (( boot_now < 1000000000 )); then
        for file in "$TIMER_DIR"/*; do
            [[ -f "$file" ]] || continue
            IFS=' ' read -r old_total old_end old_ding old_color old_paused old_comment < "$file" || continue
            [[ "$old_end" =~ ^[0-9]+$ ]] || continue
            if (( old_end >= 1000000000 )); then
                has_legacy=1
                break
            fi
        done
    fi

    if (( has_legacy )); then
        timer_wall_now_into wall_now || return 1
        for file in "$TIMER_DIR"/*; do
            [[ -f "$file" ]] || continue
            old_total='' old_end='' old_ding='' old_color='' old_paused=0 old_comment=''
            IFS=' ' read -r old_total old_end old_ding old_color old_paused old_comment < "$file" || continue
            [[ "$old_end" =~ ^[0-9]+$ ]] || continue
            (( old_end >= 1000000000 )) || continue

            if [[ "$old_paused" =~ ^[0-9]+$ ]] && (( old_paused > 0 )); then
                remaining=$((old_end - old_paused))
                new_paused=$boot_now
            else
                remaining=$((old_end - wall_now))
                new_paused=0
            fi
            new_end=$((boot_now + remaining))
            timer_write_record_values "$file" "$old_total" "$new_end" "$old_ding" "$old_color" "$new_paused" "$old_comment" || return 1
        done
    fi

    temp=$(mktemp "$TIMER_DIR/.clock-domain.XXXXXX") || return 1
    if ! printf 'boottime-v1\n' > "$temp" || ! mv -f -- "$temp" "$marker"; then
        rm -f -- "$temp"
        return 1
    fi
}

# Timer files are shared by UI-triggered actions and the background daemon.
# Serialize every read/modify/write transaction with one stable lock file.
# It is hidden so the daemon's timer-file glob never treats it as a timer.
timer_with_lock() {
    local callback="$1" lock_fd status
    shift
    timer_ensure_dirs || return 1
    command -v flock >/dev/null 2>&1 || {
        printf 'timer: flock is required for safe timer state updates\n' >&2
        return 1
    }
    exec {lock_fd}>>"$TIMER_DIR/.state.lock" || return 1
    flock -x "$lock_fd" || {
        exec {lock_fd}>&-
        return 1
    }
    "$callback" "$@"
    status=$?
    # The lock is attached to the shared open-file description. Closing the
    # last descriptor releases it, so launching a second external `flock -u`
    # process here is unnecessary on every timer poll/action.
    exec {lock_fd}>&-
    return "$status"
}

say() {
    [[ -n "$1" ]] && echo "$1" | festival --tts --language russian &>/dev/null &
}

get_color() {
    local mode="${1:-full}" min_color="${2:-#000000}" max_color="${3:-#ffffff}"
    local min_hex max_hex i low high value result="" part

    case "$mode" in
        light) min_hex="808080"; max_hex="ffffff" ;;
        dark) min_hex="000000"; max_hex="7f7f7f" ;;
        custom)
            min_hex="${min_color#\#}"
            max_hex="${max_color#\#}"
            [[ "$min_hex" =~ ^[0-9a-fA-F]{6}$ ]] || min_hex="000000"
            [[ "$max_hex" =~ ^[0-9a-fA-F]{6}$ ]] || max_hex="ffffff"
            ;;
        *) min_hex="000000"; max_hex="ffffff" ;;
    esac

    for ((i = 0; i < 3; i++)); do
        low=$((16#${min_hex:i*2:2}))
        high=$((16#${max_hex:i*2:2}))
        if (( low > high )); then
            value=$low
            low=$high
            high=$value
        fi
        value=$((low + RANDOM % (high - low + 1)))
        printf -v part '%02x' "$value"
        result+="$part"
    done

    printf '%s\n' "$result"
}

# Escape a JSON string directly into a caller variable. The timer daemon runs
# this twice for every timer on every one-second poll; command substitution
# around json_escape would create two subshells per timer per cycle.
json_escape_into() {
    local output_var="$1" value="${2-}" char escaped_char out="" i code
    local LC_ALL=C
    for ((i = 0; i < ${#value}; i++)); do
        char="${value:i:1}"
        case "$char" in
            $'\\') out+='\\' ;;
            '"') out+='\"' ;;
            $'\b') out+='\b' ;;
            $'\f') out+='\f' ;;
            $'\n') out+='\n' ;;
            $'\r') out+='\r' ;;
            $'\t') out+='\t' ;;
            *)
                printf -v code '%d' "'$char"
                if (( code < 32 || code == 127 )); then
                    printf -v escaped_char '\\u%04x' "$code"
                    out+="$escaped_char"
                else
                    out+="$char"
                fi
                ;;
        esac
    done
    printf -v "$output_var" '%s' "$out"
}

# Preserve the stdout-based interface for existing callers.
json_escape() {
    local encoded_result
    json_escape_into encoded_result "${1-}"
    printf '%s' "$encoded_result"
}

# Wrap already-serialized timer records in a JSON array without launching jq
# on every daemon tick. Entries are produced by timer_process_entry_locked,
# which owns JSON escaping for all string fields. The caller-variable variant
# lets the daemon assemble its batch while holding the shared state lock without
# a command-substitution subshell.
timer_entries_to_json_into() {
    local output_var="$1" serialized_json='[' entry first=1
    shift
    for entry in "$@"; do
        (( first )) || serialized_json+=,
        serialized_json+="$entry"
        first=0
    done
    serialized_json+=']'
    printf -v "$output_var" '%s' "$serialized_json"
}

timer_entries_to_json() {
    local result
    timer_entries_to_json_into result "$@"
    printf '%s\n' "$result"
}
format_time() {
    local total_seconds=$1 hours minutes seconds time_str
    hours=$((total_seconds / 3600))
    minutes=$(((total_seconds % 3600) / 60))
    seconds=$((total_seconds % 60))
    printf -v time_str "%02d:%02d:%02d" "$hours" "$minutes" "$seconds"
    time_str=${time_str##00:}
    printf '%s\n' "$time_str"
}

# Assign the formatted value directly in the caller's scope. The timer daemon
# runs this twice per timer entry per tick; command substitution around
# format_time would otherwise fork a subshell for each value.
format_time_into() {
    local output_var="$1" total_seconds="$2" hours minutes seconds time_str
    hours=$((total_seconds / 3600))
    minutes=$(((total_seconds % 3600) / 60))
    seconds=$((total_seconds % 60))
    printf -v time_str "%02d:%02d:%02d" "$hours" "$minutes" "$seconds"
    time_str=${time_str##00:}
    printf -v "$output_var" '%s' "$time_str"
}

read_timer_file() {
    local file="$1" elapsed_file
    [[ -f "$file" ]] || return 1
    timer_ensure_clock_domain_locked || return 1
    # A duration restart updates the timer record and cumulative elapsed
    # sidecar as one logical transaction. Replay its committed journal before
    # exposing either file so a process interruption cannot split generations.
    timer_recover_interval_transaction_locked "$file" || return 1
    IFS=' ' read -r total_time end_time ding color paused_at comment < "$file"

    # Keep cumulative elapsed time separately from the current countdown
    # interval. The hidden sidecar is ignored by the daemon's timer-file glob,
    # while legacy timer files continue to work with an implicit zero offset.
    elapsed_file="$TIMER_DIR/.elapsed-${file##*/}"
    timer_elapsed_offset=0
    if [[ -f "$elapsed_file" ]]; then
        IFS= read -r timer_elapsed_offset < "$elapsed_file" || timer_elapsed_offset=0
        [[ "$timer_elapsed_offset" =~ ^[0-9]+$ ]] || timer_elapsed_offset=0
    fi
}

# Store cumulative elapsed seconds atomically. Callers already hold the
# shared timer lock, so the timer record and its sidecar are never observed
# halfway through a normal UI/daemon transaction.
write_timer_elapsed_offset() {
    local file="$1" value="$2" elapsed_file temp
    [[ "$value" =~ ^[0-9]+$ ]] || return 1
    elapsed_file="$TIMER_DIR/.elapsed-${file##*/}"
    if (( value == 0 )); then
        rm -f -- "$elapsed_file"
        return 0
    fi
    temp=$(mktemp "$TIMER_DIR/.timer-elapsed.XXXXXX") || return 1
    if ! printf '%s\n' "$value" > "$temp"; then
        rm -f -- "$temp"
        return 1
    fi
    if ! mv -f -- "$temp" "$elapsed_file"; then
        rm -f -- "$temp"
        return 1
    fi
}

# Publish complete timer records atomically. Readers never observe a truncated
# file, even if Quickshell or the daemon is interrupted during an update.
timer_write_record_values() {
    local file="$1" total="$2" end="$3" ding_value="$4" color_value="$5" paused="$6" note="$7" temp
    temp=$(mktemp "$TIMER_DIR/.timer-write.XXXXXX") || return 1
    if ! printf '%s %s %s %s %s %s\n' "$total" "$end" "$ding_value" "$color_value" "$paused" "$note" > "$temp"; then
        rm -f "$temp"
        return 1
    fi
    # mktemp creates a private 0600 file already; retain that mode through
    # the atomic rename without spawning chmod.
    if ! mv -f -- "$temp" "$file"; then
        rm -f "$temp"
        return 1
    fi
}

write_timer_file() {
    timer_write_record_values "$1" "$total_time" "$end_time" "$ding" "$color" "$paused_at" "$comment"
}

timer_create_file() {
    local file="$1" contents="$2" temp
    timer_ensure_clock_domain_locked || return 1
    temp=$(mktemp "$TIMER_DIR/.timer-create.XXXXXX") || return 1
    if ! printf '%s\n' "$contents" > "$temp"; then
        rm -f "$temp"
        return 1
    fi
    # mktemp creates a private 0600 file already; retain that mode through
    # the atomic rename without an additional chmod process.
    if ! mv -f -- "$temp" "$file"; then
        rm -f "$temp"
        return 1
    fi
}

# Commit a timer interval restart through an atomically published journal. The timer
# record and elapsed sidecar are separate files, so two independent renames
# alone are not crash-atomic. The journal is the single commit point; recovery
# idempotently writes both files and removes the journal only after both writes
# succeed. All callers hold .state.lock through timer_with_lock.
timer_interval_transaction_path_into() {
    local output_var="$1" file="$2"
    printf -v "$output_var" '%s/.timer-interval-%s.txn' "$TIMER_DIR" "${file##*/}"
}

timer_recover_interval_transaction_locked() {
    local file="$1" journal new_offset record
    local new_total new_end new_ding new_color new_paused new_comment journal_fd
    timer_interval_transaction_path_into journal "$file"
    [[ -f "$journal" ]] || return 0

    exec {journal_fd}<"$journal" || return 1
    IFS= read -r new_offset <&"$journal_fd" || {
        exec {journal_fd}<&-
        return 1
    }
    IFS= read -r record <&"$journal_fd" || {
        exec {journal_fd}<&-
        return 1
    }
    exec {journal_fd}<&-

    [[ "$new_offset" =~ ^[0-9]+$ ]] || return 1
    IFS=' ' read -r new_total new_end new_ding new_color new_paused new_comment <<< "$record"
    [[ "$new_total" =~ ^[0-9]+$ && "$new_end" =~ ^[0-9]+$ &&
       "$new_ding" =~ ^[01]$ && "$new_color" =~ ^[0-9a-fA-F]{6}$ &&
       "$new_paused" =~ ^[0-9]+$ ]] || return 1

    timer_write_record_values "$file" "$new_total" "$new_end" "$new_ding" "$new_color" "$new_paused" "$new_comment" || return 1
    write_timer_elapsed_offset "$file" "$new_offset" || return 1
    rm -f -- "$journal" || return 1
}

timer_commit_interval_transaction_locked() {
    local file="$1" new_offset="$2" new_total="$3" new_end="$4"
    local new_ding="$5" new_color="$6" new_paused="$7" new_comment="$8"
    local journal temp
    [[ "$new_offset" =~ ^[0-9]+$ ]] || return 1
    timer_interval_transaction_path_into journal "$file"
    temp=$(mktemp "$TIMER_DIR/.timer-interval.XXXXXX") || return 1
    if ! printf '%s\n%s %s %s %s %s %s\n' \
        "$new_offset" "$new_total" "$new_end" "$new_ding" \
        "$new_color" "$new_paused" "$new_comment" > "$temp"; then
        rm -f -- "$temp"
        return 1
    fi
    if ! mv -f -- "$temp" "$journal"; then
        rm -f -- "$temp"
        return 1
    fi
    timer_recover_interval_transaction_locked "$file"
}

