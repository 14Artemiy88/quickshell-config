#!/bin/bash

# Format one byte count using Bash arithmetic/printf and decimal units.
# The divisors are powers of 1000, so the displayed KB/MB/GB/TB labels match
# the decimal convention used by most transfer clients and network tools.
# The result is returned in FORMAT_BYTES_RESULT so callers can batch values
# without command substitutions or external formatter processes.
_format_bytes_value() {
    local bytes="${1:-0}" bytes_num divisor unit whole remainder fraction
    bytes="${bytes%%.*}"
    [[ "$bytes" =~ ^[0-9]+$ ]] || bytes=0
    # Normalize decimal strings before arithmetic: Bash otherwise treats a
    # leading zero as octal in some arithmetic contexts.
    while [[ ${#bytes} -gt 1 && "$bytes" == 0* ]]; do bytes="${bytes#0}"; done
    bytes_num=$((10#$bytes))

    divisor=1
    unit=''
    if (( bytes_num >= 1000000000000 )); then
        divisor=1000000000000; unit=TB
    elif (( bytes_num >= 1000000000 )); then
        divisor=1000000000; unit=GB
    elif (( bytes_num >= 1000000 )); then
        divisor=1000000; unit=MB
    elif (( bytes_num >= 1000 )); then
        divisor=1000; unit=KB
    fi

    if [[ -z "$unit" ]]; then
        printf -v FORMAT_BYTES_RESULT '%d B' "$bytes_num"
        return 0
    fi
    whole=$((bytes_num / divisor))
    remainder=$((bytes_num % divisor))
    # remainder < 2^40, so multiplying it by 100 fits signed 64-bit math.
    fraction=$((remainder * 100 / divisor))
    (( fraction < 0 )) && fraction=0
    (( fraction > 99 )) && fraction=99
    printf -v FORMAT_BYTES_RESULT '%d.%02d %s' "$whole" "$fraction" "$unit"
}

format_bytes() {
    _format_bytes_value "${1:-0}"
    printf '%s\n' "$FORMAT_BYTES_RESULT"
}

# Batch formatter for callers that need several totals/rates at once. Values
# are available in FORMATTED_BYTES_BATCH for same-shell callers; stdout remains
# available for tests or other consumers that prefer line-oriented output.
format_bytes_batch_values() {
    local value
    FORMATTED_BYTES_BATCH=()
    for value in "$@"; do
        _format_bytes_value "$value"
        FORMATTED_BYTES_BATCH+=("$FORMAT_BYTES_RESULT")
    done
}

format_bytes_batch() {
    format_bytes_batch_values "$@"
    ((${#FORMATTED_BYTES_BATCH[@]})) || return 0
    printf '%s\n' "${FORMATTED_BYTES_BATCH[@]}"
}

escape_json_string() {
    local value="${1:-}"
    value="${value//\\/\\\\}"
    value="${value//\"/\\\"}"
    printf '%s' "$value"
}

# Assemble collector files into one validated System Monitor payload. Parsing,
# shape validation, per-section fallback and final encoding happen in one jq
# process instead of cat + jq validation for each section and a fifth jq to
# combine them. One invalid collector must not blank the healthy sections.
system_monitor_assemble_payload() {
    local top_file="${1:-}" net_file="${2:-}" vol_file="${3:-}" network_file="${4:-}"
    jq -n \
        --rawfile top "$top_file" \
        --rawfile net "$net_file" \
        --rawfile vol "$vol_file" \
        --rawfile network "$network_file" '
        def decode($raw): try ($raw | fromjson) catch null;
        def safe_top($raw):
            decode($raw) as $v |
            if (($v | type) == "object" and ($v.cpu | type) == "array" and ($v.mem | type) == "array")
            then $v else {cpu: [], mem: []} end;
        def safe_net($raw):
            decode($raw) as $v |
            if (($v | type) == "object" and
                ($v.down | type) == "string" and ($v.up | type) == "string" and
                ($v.speed_down | type) == "string" and ($v.speed_up | type) == "string")
            then ($v + {
                sample_ready: (if ($v.sample_ready | type) == "boolean" then $v.sample_ready else false end),
                speed_ready: (if ($v.speed_ready | type) == "boolean" then $v.speed_ready else false end)
            })
            else {down: "0 B", up: "0 B", speed_down: "0 B/s", speed_up: "0 B/s", sample_ready: false, speed_ready: false} end;
        def safe_volumes($raw):
            decode($raw) as $v |
            if (($v | type) == "array" and all($v[]; type == "object" and
                (.num | type) == "string" and (.value | type) == "string" and (.name | type) == "string"))
            then $v else [] end;
        def safe_network($raw):
            decode($raw) as $v |
            if (($v | type) == "array" and all($v[]; type == "object" and
                (.name | type) == "string" and (.type | type) == "string" and (.status | type) == "string"))
            then [$v[] | . + {
                device: (if (.device | type) == "string" then .device else "" end),
                kind: (if (.kind | type) == "string" then .kind else "" end)
            }]
            else [] end;
        {
            top_apps: safe_top($top),
            net_stat: safe_net($net),
            volumes: safe_volumes($vol),
            network: safe_network($network)
        }
    '
}


# Select where Network Stat cumulative totals live. The session state belongs
# in XDG_RUNTIME_DIR and therefore disappears at reboot; the persistent state
# lives in XDG_STATE_HOME only after the user opts in.
network_stat_select_totals_file() {
    local session_file="$1" persistent_file="$2" mode_file="$3" persist="${4:-0}" boot_id_file="${5:-/proc/sys/kernel/random/boot_id}"
    local previous_mode='' current_boot='' stored_version='' stored_down='' stored_up='' stored_boot='' selected_mode='' temp=''
    if [[ -r "$mode_file" ]]; then IFS= read -r previous_mode < "$mode_file" || true; fi
    [[ "$persist" == "1" ]] && selected_mode='persistent' || selected_mode='session'

    if [[ "$selected_mode" == 'persistent' ]]; then
        # First opt-in during this boot: continue the in-memory session total
        # instead of reseeding it from the interface counters. Do not overwrite
        # an existing persistent history from earlier boots.
        if [[ ! -f "$persistent_file" && -r "$session_file" ]]; then
            if [[ -r "$boot_id_file" ]]; then IFS= read -r current_boot < "$boot_id_file" || true; fi
            IFS=' ' read -r stored_version stored_down stored_up stored_boot < "$session_file" || true
            if [[ "$stored_version" == 'v2' && "$stored_boot" == "$current_boot" && "$current_boot" =~ ^[a-fA-F0-9-]+$ ]]; then
                temp="$(mktemp "${persistent_file}.tmp.XXXXXX" 2>/dev/null)" || temp=''
                if [[ -n "$temp" ]]; then
                    if cp -- "$session_file" "$temp" 2>/dev/null && chmod 600 "$temp" 2>/dev/null && mv -f -- "$temp" "$persistent_file"; then
                        :
                    else
                        rm -f -- "$temp"
                    fi
                fi
            fi
        fi
        NETWORK_STAT_TOTALS_PATH="$persistent_file"
    else
        # Switching back to session-only mode starts from the currently visible
        # kernel counters. The old persistent total is never copied into the
        # runtime session file.
        if [[ "$previous_mode" == 'persistent' ]]; then
            rm -f -- "$session_file" "${session_file}.lock" 2>/dev/null || true
        fi
        NETWORK_STAT_TOTALS_PATH="$session_file"
    fi

    if [[ "$previous_mode" != "$selected_mode" ]]; then
        temp="$(mktemp "${mode_file}.tmp.XXXXXX" 2>/dev/null)" || temp=''
        if [[ -n "$temp" ]]; then
            if printf '%s\n' "$selected_mode" > "$temp" && chmod 600 "$temp" 2>/dev/null && mv -f -- "$temp" "$mode_file"; then
                :
            else
                rm -f -- "$temp"
            fi
        fi
    fi
}

