#!/bin/bash

# Opt-in diagnostics for NetworkManager connection enumeration. These hooks
# remain dormant during ordinary polling unless the diagnostic explicitly
# exports NETWORK_COLLECTOR_PROFILE_FILE and NETWORK_COLLECTOR_PROFILE_RUN_ID.
_network_connections_profile_enabled() {
    [[ -n "${NETWORK_COLLECTOR_PROFILE_FILE:-}" && -n "${NETWORK_COLLECTOR_PROFILE_RUN_ID:-}" ]]
}

_network_connections_profile_event() {
    _network_connections_profile_enabled || return 0
    printf '%s\t%s\t%s\t%s\n' \
        "$NETWORK_COLLECTOR_PROFILE_RUN_ID" "${NETWORK_COLLECTOR_PROFILE_KIND:-network_connections}" "$1" "${2:-1}" \
        >> "$NETWORK_COLLECTOR_PROFILE_FILE" 2>/dev/null || true
}

_network_connections_profile_now_us() {
    [[ "${NETWORK_COLLECTOR_PROFILE_FORCE_DATE:-0}" == 1 ]] && return 1
    local value="${EPOCHREALTIME:-}" seconds fraction
    [[ "$value" =~ ^([0-9]+)\.([0-9]+)$ ]] || return 1
    seconds="${BASH_REMATCH[1]}"
    fraction="${BASH_REMATCH[2]}000000"
    fraction="${fraction:0:6}"
    _NETWORK_CONNECTIONS_PROFILE_NOW_US=$((10#$seconds * 1000000 + 10#$fraction))
}

_network_connections_profile_timing() {
    local metric="$1" start="$2" end="$3"
    [[ "$start" =~ ^[0-9]+$ && "$end" =~ ^[0-9]+$ ]] || return 0
    (( end >= start )) || return 0
    _network_connections_profile_event "$metric" "$((end - start))"
}


_get_network_connections_unlocked() {
    local cache_file="$1"
    local cache_time_file="$2"
    # Bash 5 provides EPOCHSECONDS without launching an external `date`
    # process on each poll. Retain the external fallback for older Bash builds.
    local now="${EPOCHSECONDS:-}" cached_payload
    local profile_enabled=0 profile_total_start='' profile_stage_start='' profile_stage_end=''
    if _network_connections_profile_enabled; then
        profile_enabled=1
        _network_connections_profile_now_us && profile_total_start="$_NETWORK_CONNECTIONS_PROFILE_NOW_US"
    fi
    if [[ ! "$now" =~ ^[0-9]+$ ]]; then
        if (( profile_enabled )); then _network_connections_profile_event exec_date 1; fi
        now=$(date +%s)
    fi

    if [[ -f "$cache_file" ]]; then
        IFS= read -r cached_payload < "$cache_file" || cached_payload=''
    fi
    if [[ -f "$cache_time_file" ]]; then
        local t
        read -r t < "$cache_time_file" || true
        if [[ "$t" =~ ^[0-9]+$ ]] && (( now >= t && now - t < 2 )) && [[ -f "$cache_file" ]]; then
            # The cached payload is one JSON line. Read it with a shell builtin
            # rather than starting `cat` on every cache hit.
            IFS= read -r cached_payload < "$cache_file" || cached_payload=''
            if [[ -n "$cached_payload" ]]; then
                if (( profile_enabled )); then _network_connections_profile_event connections_cache_recheck_hit 1; fi
                printf '%s\n' "$cached_payload"
            fi
            if (( profile_enabled )); then
                _network_connections_profile_now_us && profile_stage_end="$_NETWORK_CONNECTIONS_PROFILE_NOW_US"
                _network_connections_profile_timing connections_locked_cache_check_us "$profile_total_start" "$profile_stage_end"
                _network_connections_profile_timing connections_refresh_total_us "$profile_total_start" "$profile_stage_end"
            fi
            return
        fi
    fi

    if (( profile_enabled )); then _network_connections_profile_event connections_cache_refresh 1; fi

    # nmcli is a D-Bus client. A stalled daemon/session bus must not hold the
    # per-cache lock forever and stall every SystemMonitor cycle. Bound the
    # refresh subprocess; on failure retain the last valid cache payload (or
    # publish an empty array when no previous payload exists) and cool down the
    # next refresh for the normal cache TTL.
    local name conn_type device icon status result nmcli_output='' nmcli_status=0
    local nmcli_timeout="${NETWORK_CONNECTIONS_NMCLI_TIMEOUT:-2s}"
    local -a entries=()
    [[ "$nmcli_timeout" =~ ^[0-9]+([.][0-9]+)?(ms|s|m)?$ ]] || nmcli_timeout='2s'
    if (( profile_enabled )); then _network_connections_profile_now_us && profile_stage_start="$_NETWORK_CONNECTIONS_PROFILE_NOW_US"; fi
    if command -v timeout >/dev/null 2>&1; then
        if (( profile_enabled )); then _network_connections_profile_event exec_timeout 1; fi
        if (( profile_enabled )); then _network_connections_profile_event exec_nmcli 1; fi
        # Keep timeout and nmcli in the owning System Monitor collector process
        # group. GNU timeout normally creates a separate process group; a
        # collector-group shutdown would then terminate timeout but could leave
        # nmcli (and its helper processes) running after the module is disabled.
        nmcli_output="$(timeout --foreground --signal=TERM --kill-after=0.25s "$nmcli_timeout" nmcli -t -e yes -g NAME,TYPE,DEVICE c 2>/dev/null)" || nmcli_status=$?
    else
        # Do not fall back to an unbounded D-Bus call on minimal installations.
        nmcli_status=127
        if (( profile_enabled )); then _network_connections_profile_event connections_timeout_unavailable 1; fi
    fi

    if (( profile_enabled )); then
        _network_connections_profile_now_us && profile_stage_end="$_NETWORK_CONNECTIONS_PROFILE_NOW_US"
        _network_connections_profile_timing connections_nmcli_command_us "$profile_stage_start" "$profile_stage_end"
        _network_connections_profile_now_us && profile_stage_start="$_NETWORK_CONNECTIONS_PROFILE_NOW_US"
    fi

    if (( nmcli_status == 0 )); then
        # nmcli terse output escapes colons and backslashes inside field values.
        # Decode those escapes and pass the three fields through NUL-delimited
        # records, so unusual connection names cannot be split by tabs or spaces.
        # All returned rows are encoded as one JSON array in one jq invocation.
        while IFS= read -r -d '' name && \
              IFS= read -r -d '' conn_type && \
              IFS= read -r -d '' device; do
            [[ -n "${name:-}" && -n "${conn_type:-}" ]] || continue
            case "$conn_type" in
                tun|bridge|loopback) continue ;;
                vpn) icon="󰒘" ;;
                802-3-ethernet) icon="󰈀" ;;
                wifi) icon="󰖩" ;;
                802-11-wireless) icon="" ;;
                bluetooth) icon="" ;;
                wireguard) icon="󰠥" ;;
                *) icon="" ;;
            esac
            [[ "${device:-}" == "--" ]] && device=''
            if [[ -n "${device:-}" ]]; then status=on; else status=off; fi
            entries+=("$name" "$icon" "$conn_type" "$status" "${device:-}")
        done < <(
            printf '%s\n' "$nmcli_output" | {
                if (( profile_enabled )); then _network_connections_profile_event exec_awk 1; fi
                awk '
            function split_record(line, field,    i, c, nextc, n) {
                field[1] = field[2] = field[3] = ""
                n = 1
                for (i = 1; i <= length(line); i++) {
                    c = substr(line, i, 1)
                    if (c == "\\" && i < length(line)) {
                        nextc = substr(line, i + 1, 1)
                        if (nextc == ":" || nextc == "\\") {
                            field[n] = field[n] nextc
                            i++
                        } else {
                            field[n] = field[n] c
                        }
                    } else if (c == ":" && n < 3) {
                        n++
                    } else {
                        field[n] = field[n] c
                    }
                }
                return n
            }
            {
                delete fields
                if (split_record($0, fields) == 3)
                    printf "%s%c%s%c%s%c", fields[1], 0, fields[2], 0, fields[3], 0
            }
        '
            }
        )
    fi

    if (( profile_enabled )); then
        _network_connections_profile_now_us && profile_stage_end="$_NETWORK_CONNECTIONS_PROFILE_NOW_US"
        _network_connections_profile_timing connections_nmcli_parse_us "$profile_stage_start" "$profile_stage_end"
        _network_connections_profile_event connections_parsed_entries "$(( ${#entries[@]} / 5 ))"
        _network_connections_profile_now_us && profile_stage_start="$_NETWORK_CONNECTIONS_PROFILE_NOW_US"
    fi

    if (( nmcli_status != 0 )); then
        if (( profile_enabled )); then _network_connections_profile_event connections_nmcli_failed 1; fi
        if (( nmcli_status == 124 || nmcli_status == 137 )); then
            if (( profile_enabled )); then _network_connections_profile_event connections_nmcli_timeout 1; fi
        fi
        if [[ -n "$cached_payload" ]]; then
            if (( profile_enabled )); then _network_connections_profile_event exec_jq 1; fi
        fi
        if [[ -n "$cached_payload" ]] && jq -e 'type == "array"' >/dev/null <<< "$cached_payload"; then
            result="$cached_payload"
            if (( profile_enabled )); then _network_connections_profile_event connections_stale_fallback 1; fi
        else
            result='[]'
            if (( profile_enabled )); then _network_connections_profile_event connections_empty_fallback 1; fi
        fi
    elif ((${#entries[@]})); then
        if (( profile_enabled )); then _network_connections_profile_event exec_jq 1; fi
        result=$(jq -cn --args '
            $ARGS.positional as $fields |
            [range(0; (($fields | length) / 5 | floor)) as $i |
                {name:$fields[$i * 5], type:$fields[$i * 5 + 1], kind:$fields[$i * 5 + 2], status:$fields[$i * 5 + 3], device:$fields[$i * 5 + 4]}]
        ' -- "${entries[@]}") || result='[]'
    else
        result='[]'
    fi
    if (( profile_enabled )); then
        _network_connections_profile_now_us && profile_stage_end="$_NETWORK_CONNECTIONS_PROFILE_NOW_US"
        _network_connections_profile_timing connections_json_encode_us "$profile_stage_start" "$profile_stage_end"
        _network_connections_profile_now_us && profile_stage_start="$_NETWORK_CONNECTIONS_PROFILE_NOW_US"
    fi

    # Publish cache payload and timestamp via temporary files. Callers hold the
    # per-cache lock, so another poll cannot observe a half-written JSON result.
    local cache_tmp time_tmp
    if (( profile_enabled )); then _network_connections_profile_event exec_mktemp 1; fi
    cache_tmp="$(mktemp "${cache_file}.tmp.XXXXXX" 2>/dev/null)" || cache_tmp=""
    if (( profile_enabled )); then _network_connections_profile_event exec_mktemp 1; fi
    time_tmp="$(mktemp "${cache_time_file}.tmp.XXXXXX" 2>/dev/null)" || time_tmp=""
    if [[ -n "$cache_tmp" && -n "$time_tmp" ]] && \
       printf '%s\n' "$result" > "$cache_tmp" && \
       printf '%s\n' "$now" > "$time_tmp"; then
        if (( profile_enabled )); then _network_connections_profile_event exec_mv 1; fi
        if mv -f -- "$cache_tmp" "$cache_file"; then
            if (( profile_enabled )); then _network_connections_profile_event exec_mv 1; fi
            mv -f -- "$time_tmp" "$cache_time_file" || { if (( profile_enabled )); then _network_connections_profile_event exec_rm 1; fi; rm -f -- "$time_tmp"; }
        else
            if (( profile_enabled )); then _network_connections_profile_event exec_rm 1; fi
            rm -f -- "$cache_tmp" "$time_tmp"
        fi
    else
        if [[ -n "$cache_tmp" ]]; then if (( profile_enabled )); then _network_connections_profile_event exec_rm 1; fi; rm -f -- "$cache_tmp"; fi
        if [[ -n "$time_tmp" ]]; then if (( profile_enabled )); then _network_connections_profile_event exec_rm 1; fi; rm -f -- "$time_tmp"; fi
    fi
    if (( profile_enabled )); then
        _network_connections_profile_now_us && profile_stage_end="$_NETWORK_CONNECTIONS_PROFILE_NOW_US"
        _network_connections_profile_timing connections_cache_publish_us "$profile_stage_start" "$profile_stage_end"
        _network_connections_profile_timing connections_refresh_total_us "$profile_total_start" "$profile_stage_end"
    fi
    printf '%s\n' "$result"
}

get_network_connections() {
    local cache_file="${1:-}"
    local cache_time_file="${2:-}"
    local now="${EPOCHSECONDS:-}" cached_at='' cached_payload=''
    local profile_enabled=0 profile_total_start='' profile_stage_end=''
    if _network_connections_profile_enabled; then
        profile_enabled=1
        _network_connections_profile_now_us && profile_total_start="$_NETWORK_CONNECTIONS_PROFILE_NOW_US"
    fi

    # A fresh cache payload is published with atomic rename, and its timestamp
    # is published atomically as well. Therefore a valid hit can be read before
    # acquiring the inter-process lock: readers still see a complete JSON line,
    # while the frequent System Monitor cache-hit path avoids a subshell and a
    # `flock` process. Expired/missing cache data continues through the locked
    # path below, which rechecks freshness after taking the lock.
    if [[ "$now" =~ ^[0-9]+$ && -n "$cache_file" && -n "$cache_time_file" && \
          -f "$cache_file" && -f "$cache_time_file" ]]; then
        IFS= read -r cached_at < "$cache_time_file" || cached_at=''
        if [[ "$cached_at" =~ ^[0-9]+$ ]] && (( now >= cached_at && now - cached_at < 2 )); then
            IFS= read -r cached_payload < "$cache_file" || cached_payload=''
            if [[ -n "$cached_payload" ]]; then
                if (( profile_enabled )); then _network_connections_profile_event connections_cache_fast_hit 1; fi
                if (( profile_enabled )); then
                    _network_connections_profile_now_us && profile_stage_end="$_NETWORK_CONNECTIONS_PROFILE_NOW_US"
                    _network_connections_profile_timing connections_cache_hit_total_us "$profile_total_start" "$profile_stage_end"
                    _network_connections_profile_timing network_connections_total_us "$profile_total_start" "$profile_stage_end"
                fi
                printf '%s\n' "$cached_payload"
                return 0
            fi
        fi
    fi

    # Recheck cache only after taking the lock on misses/expired data. Multiple
    # concurrent polls then share one nmcli execution, and each reader sees a
    # complete cached JSON file.
    if [[ "$now" =~ ^[0-9]+$ ]]; then
        if (( profile_enabled )); then _network_connections_profile_event connections_cache_fast_miss 1; fi
    else
        if (( profile_enabled )); then _network_connections_profile_event connections_cache_fast_path_unavailable 1; fi
    fi
    if command -v flock >/dev/null 2>&1 && [[ -n "$cache_file" ]]; then
        if (( profile_enabled )); then _network_connections_profile_event exec_flock 1; fi
        (
            # Restrictive umask secures a newly-created lock file without
            # launching chmod on each cache lookup. Existing locks were
            # already hardened by earlier versions.
            umask 077
            exec 9>>"${cache_file}.lock" || exit 1
            flock -x 9 || exit 1
            _get_network_connections_unlocked "$cache_file" "$cache_time_file"
        )
    else
        _get_network_connections_unlocked "$cache_file" "$cache_time_file"
    fi
    if (( profile_enabled )); then
        _network_connections_profile_now_us && profile_stage_end="$_NETWORK_CONNECTIONS_PROFILE_NOW_US"
        _network_connections_profile_timing network_connections_total_us "$profile_total_start" "$profile_stage_end"
    fi
}
