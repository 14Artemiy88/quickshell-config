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
    local value="" seconds fraction
    if [[ "${NETWORK_COLLECTOR_PROFILE_FORCE_UPTIME:-0}" != 1 ]]; then
        value="${EPOCHREALTIME:-}"
        if [[ "$value" =~ ^([0-9]+)\.([0-9]+)$ ]]; then
            seconds="${BASH_REMATCH[1]}"
            fraction="${BASH_REMATCH[2]}000000"
            fraction="${fraction:0:6}"
            _NETWORK_CONNECTIONS_PROFILE_NOW_US=$((10#$seconds * 1000000 + 10#$fraction))
            return 0
        fi
    fi

    # Bash < 5.0 has no EPOCHREALTIME. /proc/uptime provides a monotonic
    # centisecond clock without spawning date in the collector hot path.
    IFS=' ' read -r value _ < /proc/uptime 2>/dev/null || return 1
    [[ "$value" =~ ^([0-9]+)\.([0-9]+)$ ]] || return 1
    seconds="${BASH_REMATCH[1]}"
    fraction="${BASH_REMATCH[2]}00"
    fraction="${fraction:0:2}"
    _NETWORK_CONNECTIONS_PROFILE_NOW_US=$((10#$seconds * 1000000 + 10#$fraction * 10000))
}

_network_connections_profile_timing() {
    local metric="$1" start="$2" end="$3"
    [[ "$start" =~ ^[0-9]+$ && "$end" =~ ^[0-9]+$ ]] || return 0
    (( end >= start )) || return 0
    _network_connections_profile_event "$metric" "$((end - start))"
}

# Set a cache lifetime that does not expire on every regular System Monitor
# poll. Keep a short freshness window for connection-list changes while
# ensuring the 2s default cadence gets an intermediate cache hit. The cache
# uses EPOCHSECONDS, so lifetime is expressed in whole seconds.
network_connections_set_cache_ttl_for_interval() {
    local interval_ms="${1:-2000}" ttl_seconds
    [[ "$interval_ms" =~ ^[0-9]+$ ]] || interval_ms=2000
    while [[ ${#interval_ms} -gt 1 && "$interval_ms" == 0* ]]; do interval_ms="${interval_ms#0}"; done
    (( interval_ms < 200 )) && interval_ms=200
    (( interval_ms > 10000 )) && interval_ms=10000

    ttl_seconds=$(((interval_ms + 999) / 1000 + 1))
    (( ttl_seconds < 2 )) && ttl_seconds=2
    (( ttl_seconds > 5 )) && ttl_seconds=5
    NETWORK_CONNECTIONS_CACHE_TTL_SECONDS="$ttl_seconds"
    export NETWORK_CONNECTIONS_CACHE_TTL_SECONDS
}

_network_connections_effective_cache_ttl() {
    local ttl="${NETWORK_CONNECTIONS_CACHE_TTL_SECONDS:-2}"
    [[ "$ttl" =~ ^[0-9]+$ ]] || ttl=2
    while [[ ${#ttl} -gt 1 && "$ttl" == 0* ]]; do ttl="${ttl#0}"; done
    (( ttl >= 1 && ttl <= 60 )) || ttl=2
    NETWORK_CONNECTIONS_EFFECTIVE_CACHE_TTL_SECONDS="$ttl"
}


# Create a collision-resistant, per-lock-holder temporary file without starting
# mktemp. The caller must already hold the cache flock. noclobber maps to an
# O_EXCL-style create, so stale files and symlinks are never truncated. The
# process-specific suffix avoids reusing another caller's pathname; mv still
# performs the final atomic publication in the cache directory.
_network_connections_create_pid_temp() {
    local output_var="${1:-}" candidate_path="${2:-}" previous_umask='' had_noclobber=0 created=0
    [[ "$output_var" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ && -n "$candidate_path" ]] || return 2
    previous_umask="$(umask)" || return 1
    [[ "$-" == *C* ]] && had_noclobber=1
    umask 077
    set -o noclobber
    if : 2>/dev/null > "$candidate_path"; then
        created=1
    fi
    (( had_noclobber )) || set +o noclobber
    umask "$previous_umask"
    (( created )) || return 1
    printf -v "$output_var" '%s' "$candidate_path"
}

# Read either the current single-file cache envelope or the legacy split
# payload/timestamp files. The envelope keeps the payload and timestamp under
# one atomic rename, so a fast reader can never combine generations.
_network_connections_read_cache() {
    local cache_file="${1:-}" cache_time_file="${2:-}" record='' rest='' cached_at='' payload=''
    NETWORK_CONNECTIONS_CACHED_AT=''
    NETWORK_CONNECTIONS_CACHED_PAYLOAD=''
    [[ -n "$cache_file" && -r "$cache_file" ]] || return 1
    IFS= read -r record < "$cache_file" || record=''
    if [[ "$record" == $'v1\t'* ]]; then
        rest="${record#*$'\t'}"
        [[ "$rest" == *$'\t'* ]] || return 1
        cached_at="${rest%%$'\t'*}"
        payload="${rest#*$'\t'}"
    else
        # Upgrade compatibility: releases before the envelope stored the
        # timestamp in a companion file and the JSON array on the first line.
        [[ -n "$cache_time_file" && -r "$cache_time_file" ]] || return 1
        IFS= read -r cached_at < "$cache_time_file" || cached_at=''
        payload="$record"
    fi
    [[ "$cached_at" =~ ^[0-9]+$ && -n "$payload" ]] || return 1
    NETWORK_CONNECTIONS_CACHED_AT="$cached_at"
    NETWORK_CONNECTIONS_CACHED_PAYLOAD="$payload"
    return 0
}


_get_network_connections_unlocked() {
    local cache_file="$1"
    local cache_time_file="$2"
    # Bash 5 provides EPOCHSECONDS without launching an external `date`
    # process on each poll. Retain the external fallback for older Bash builds.
    local now="${EPOCHSECONDS:-}" cached_payload
    local cache_ttl
    local cache_lock_held="${3:-0}"
    _network_connections_effective_cache_ttl
    cache_ttl="$NETWORK_CONNECTIONS_EFFECTIVE_CACHE_TTL_SECONDS"
    local profile_enabled=0 profile_total_start='' profile_stage_start='' profile_stage_end=''
    if _network_connections_profile_enabled; then
        profile_enabled=1
        _network_connections_profile_now_us && profile_total_start="$_NETWORK_CONNECTIONS_PROFILE_NOW_US"
    fi
    if [[ ! "$now" =~ ^[0-9]+$ ]]; then
        if (( profile_enabled )); then _network_connections_profile_event exec_date 1; fi
        now=$(date +%s)
    fi

    _network_connections_read_cache "$cache_file" "$cache_time_file" || true
    cached_payload="$NETWORK_CONNECTIONS_CACHED_PAYLOAD"
    local cached_at="$NETWORK_CONNECTIONS_CACHED_AT"
    if [[ "$cached_at" =~ ^[0-9]+$ ]] && (( now >= cached_at && now - cached_at < cache_ttl )) && [[ -n "$cached_payload" ]]; then
        if (( profile_enabled )); then _network_connections_profile_event connections_cache_recheck_hit 1; fi
        printf '%s\n' "$cached_payload"
        if (( profile_enabled )); then
            _network_connections_profile_now_us && profile_stage_end="$_NETWORK_CONNECTIONS_PROFILE_NOW_US"
            _network_connections_profile_timing connections_locked_cache_check_us "$profile_total_start" "$profile_stage_end"
            _network_connections_profile_timing connections_refresh_total_us "$profile_total_start" "$profile_stage_end"
        fi
        return
    fi

    if (( profile_enabled )); then _network_connections_profile_event connections_cache_refresh 1; fi

    # nmcli is a D-Bus client. A stalled daemon/session bus must not hold the
    # per-cache lock forever and stall every SystemMonitor cycle. Bound the
    # refresh subprocess; on failure retain the last valid cache payload (or
    # publish an empty array when no previous payload exists) and cool down the
    # next refresh for the normal cache TTL.
    local name conn_type device icon status result nmcli_output='' nmcli_status=0
    local parsed_entry_count=0 awk_json_output=''
    local json_encoder="${NETWORK_CONNECTIONS_JSON_ENCODER:-awk}"
    # Direct timeout|nmcli|AWK streaming avoids capturing and retransmitting
    # the complete nmcli payload. Set NETWORK_CONNECTIONS_AWK_INPUT=pipe to
    # use the previous captured-output path for rollback/diagnosis.
    local awk_input_mode="${NETWORK_CONNECTIONS_AWK_INPUT:-stream}"
    local awk_encoder_file="${BASH_SOURCE[0]%/*}/network_connections_json.awk"
    local nmcli_timeout="${NETWORK_CONNECTIONS_NMCLI_TIMEOUT:-2s}"
    local -a entries=()
    [[ "$nmcli_timeout" =~ ^[0-9]+([.][0-9]+)?(ms|s|m)?$ ]] || nmcli_timeout='2s'

    # Streaming AWK mode avoids capturing the full nmcli output in a Bash
    # variable and feeding it through a second printf|awk pipeline. `pipefail`
    # runs only inside this command substitution, so timeout/nmcli failures
    # remain visible even though AWK can emit a syntactically complete partial
    # JSON document after its input closes. On any pipeline failure the partial
    # document is discarded and the ordinary stale-cache fallback is used.
    if [[ "$json_encoder" == "awk" && "$awk_input_mode" == "stream" ]]; then
        if (( profile_enabled )); then _network_connections_profile_now_us && profile_stage_start="$_NETWORK_CONNECTIONS_PROFILE_NOW_US"; fi
        if command -v timeout >/dev/null 2>&1; then
            if (( profile_enabled )); then
                _network_connections_profile_event exec_timeout 1
                _network_connections_profile_event exec_nmcli 1
                _network_connections_profile_event exec_awk 1
                _network_connections_profile_event connections_awk_input_stream 1
            fi
            # Keep timeout, nmcli and AWK in the owning collector process
            # group; --foreground prevents a daemon child from escaping group
            # cancellation when the module is disabled.
            if awk_json_output="$(set -o pipefail; timeout --foreground --signal=TERM --kill-after=0.25s "$nmcli_timeout" nmcli -t -e yes -g NAME,TYPE,DEVICE c 2>/dev/null | awk -f "$awk_encoder_file")"; then
                nmcli_status=0
            else
                nmcli_status=$?
                awk_json_output=''
            fi
        else
            nmcli_status=127
            if (( profile_enabled )); then _network_connections_profile_event connections_timeout_unavailable 1; fi
        fi
        if (( profile_enabled )); then
            _network_connections_profile_now_us && profile_stage_end="$_NETWORK_CONNECTIONS_PROFILE_NOW_US"
            _network_connections_profile_timing connections_nmcli_stream_parse_us "$profile_stage_start" "$profile_stage_end"
        fi
        if (( nmcli_status == 0 )); then
            parsed_entry_count="${awk_json_output##*$'\n'}"
            result="${awk_json_output%$'\n'*}"
            [[ "$parsed_entry_count" =~ ^[0-9]+$ && -n "$result" ]] || {
                nmcli_status=1
                parsed_entry_count=0
                result=''
            }
            if (( nmcli_status == 0 && profile_enabled )); then _network_connections_profile_event connections_json_awk_encode 1; fi
        fi
        if (( profile_enabled )); then _network_connections_profile_now_us && profile_stage_start="$_NETWORK_CONNECTIONS_PROFILE_NOW_US"; fi
    else
        if (( profile_enabled )); then _network_connections_profile_now_us && profile_stage_start="$_NETWORK_CONNECTIONS_PROFILE_NOW_US"; fi
        if command -v timeout >/dev/null 2>&1; then
            if (( profile_enabled )); then _network_connections_profile_event exec_timeout 1; fi
            if (( profile_enabled )); then _network_connections_profile_event exec_nmcli 1; fi
            # Keep timeout and nmcli in the owning System Monitor collector
            # process group. GNU timeout normally creates a separate process
            # group; a collector-group shutdown could then terminate timeout
            # but leave nmcli (and its helper processes) running.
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
            if [[ "$json_encoder" == "awk" ]]; then
                # The production AWK encoder decodes terse fields and emits JSON
                # in the same pass. The final line carries a row count; JSON
                # string newlines are escaped, so framing is unambiguous.
                if (( profile_enabled )); then _network_connections_profile_event exec_awk 1; fi
                if [[ "$awk_input_mode" == "here_string" ]]; then
                    if (( profile_enabled )); then _network_connections_profile_event connections_awk_input_here_string 1; fi
                    awk_json_output="$(awk -f "$awk_encoder_file" <<< "$nmcli_output")" || awk_json_output=$'\n0'
                else
                    if (( profile_enabled )); then _network_connections_profile_event connections_awk_input_pipe 1; fi
                    awk_json_output="$(printf '%s\n' "$nmcli_output" | awk -f "$awk_encoder_file")" || awk_json_output=$'\n0'
                fi
                parsed_entry_count="${awk_json_output##*$'\n'}"
                result="${awk_json_output%$'\n'*}"
                [[ "$parsed_entry_count" =~ ^[0-9]+$ && -n "$result" ]] || {
                    parsed_entry_count=0
                    result='[]'
                }
                if (( profile_enabled )); then _network_connections_profile_event connections_json_awk_encode 1; fi
            else
                # jq remains the reference path. nmcli terse output escapes
                # colons and backslashes; decode to NUL-delimited fields so
                # arbitrary spaces/tabs cannot change row boundaries.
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
                parsed_entry_count=$(( ${#entries[@]} / 5 ))
            fi
        fi
        if (( profile_enabled )); then
            _network_connections_profile_now_us && profile_stage_end="$_NETWORK_CONNECTIONS_PROFILE_NOW_US"
            _network_connections_profile_timing connections_nmcli_parse_us "$profile_stage_start" "$profile_stage_end"
        fi
    fi

    if (( profile_enabled )); then
        _network_connections_profile_event connections_parsed_entries "$parsed_entry_count"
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
    elif [[ "${NETWORK_CONNECTIONS_JSON_ENCODER:-awk}" == "awk" ]]; then
        # result already contains the JSON array produced with the AWK parse pass.
        :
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

    # Publish payload+timestamp with one atomic replacement by default. Set
    # NETWORK_CONNECTIONS_SINGLE_FILE_CACHE=0 to use the legacy split writer
    # for diagnosis or rollback. Under the held cache lock, the default
    # writer uses an O_EXCL PID-qualified temp and retains atomic mv. Set
    # NETWORK_CONNECTIONS_CACHE_TEMP_MODE=mktemp to use random mktemp instead.
    local cache_tmp='' time_tmp='' cache_published=0
    if [[ "${NETWORK_CONNECTIONS_SINGLE_FILE_CACHE:-1}" == "1" && -n "$cache_file" ]]; then
        if [[ "${NETWORK_CONNECTIONS_CACHE_TEMP_MODE:-pid}" == "pid" && "$cache_lock_held" == "1" ]]; then
            local pid_temp_path="${cache_file}.tmp.${BASHPID:-$$}.${RANDOM}${RANDOM}"
            if _network_connections_create_pid_temp cache_tmp "$pid_temp_path"; then
                if (( profile_enabled )); then _network_connections_profile_event connections_cache_pid_temp 1; fi
            fi
        fi
        if [[ -z "$cache_tmp" ]]; then
            if (( profile_enabled )); then _network_connections_profile_event exec_mktemp 1; fi
            cache_tmp="$(mktemp "${cache_file}.tmp.XXXXXX" 2>/dev/null)" || cache_tmp=""
        fi
        if [[ -n "$cache_tmp" ]] && printf 'v1\t%s\t%s\n' "$now" "$result" > "$cache_tmp"; then
            if (( profile_enabled )); then _network_connections_profile_event exec_mv 1; fi
            if mv -f -- "$cache_tmp" "$cache_file"; then
                cache_published=1
                # Do not leave a fresh-looking legacy timestamp beside the
                # new envelope: an older release would mistake the envelope
                # line for raw JSON on its split-cache fast path. Removing the
                # companion forces a safe refresh if the user rolls back.
                if [[ -n "$cache_time_file" && -e "$cache_time_file" ]]; then
                    if (( profile_enabled )); then _network_connections_profile_event exec_rm 1; fi
                    rm -f -- "$cache_time_file"
                fi
            else
                if (( profile_enabled )); then _network_connections_profile_event exec_rm 1; fi
                rm -f -- "$cache_tmp"
            fi
        elif [[ -n "$cache_tmp" ]]; then
            if (( profile_enabled )); then _network_connections_profile_event exec_rm 1; fi
            rm -f -- "$cache_tmp"
        fi
    fi
    if (( ! cache_published )); then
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
    local cache_ttl
    _network_connections_effective_cache_ttl
    cache_ttl="$NETWORK_CONNECTIONS_EFFECTIVE_CACHE_TTL_SECONDS"
    local profile_enabled=0 profile_total_start='' profile_stage_end=''
    if _network_connections_profile_enabled; then
        profile_enabled=1
        _network_connections_profile_now_us && profile_total_start="$_NETWORK_CONNECTIONS_PROFILE_NOW_US"
    fi

    # A fresh cache payload is published through an atomic rename. The default
    # v1 envelope carries timestamp and JSON together; the legacy format keeps
    # its timestamp in a separate atomically-renamed companion file. Therefore
    # a valid hit can be read before acquiring the inter-process lock: readers
    # still see a complete cache generation, while frequent cache hits avoid a
    # subshell and `flock`. Expired/missing data is rechecked under the lock.
    if [[ "$now" =~ ^[0-9]+$ && -n "$cache_file" && -f "$cache_file" ]]; then
        _network_connections_read_cache "$cache_file" "$cache_time_file" || true
        cached_at="$NETWORK_CONNECTIONS_CACHED_AT"
        cached_payload="$NETWORK_CONNECTIONS_CACHED_PAYLOAD"
        if [[ "$cached_at" =~ ^[0-9]+$ ]] && (( now >= cached_at && now - cached_at < cache_ttl )); then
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
            _get_network_connections_unlocked "$cache_file" "$cache_time_file" 1
        )
    else
        _get_network_connections_unlocked "$cache_file" "$cache_time_file" 0
    fi
    if (( profile_enabled )); then
        _network_connections_profile_now_us && profile_stage_end="$_NETWORK_CONNECTIONS_PROFILE_NOW_US"
        _network_connections_profile_timing network_connections_total_us "$profile_total_start" "$profile_stage_end"
    fi
}
