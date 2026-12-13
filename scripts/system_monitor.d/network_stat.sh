#!/bin/bash

# Opt-in diagnostics for the Network Stat collector. All hooks are inert unless
# NETWORK_COLLECTOR_PROFILE_FILE and NETWORK_COLLECTOR_PROFILE_RUN_ID are set.
# Timing breakdowns use Bash EPOCHREALTIME only; on older Bash the diagnostic
# driver measures whole-call wall time with GNU date to avoid clock-process
# overhead inside the collector's hot loops.
_network_stat_profile_enabled() {
    [[ -n "${NETWORK_COLLECTOR_PROFILE_FILE:-}" && -n "${NETWORK_COLLECTOR_PROFILE_RUN_ID:-}" ]]
}

_network_stat_profile_event() {
    _network_stat_profile_enabled || return 0
    printf '%s\t%s\t%s\t%s\n' \
        "$NETWORK_COLLECTOR_PROFILE_RUN_ID" "${NETWORK_COLLECTOR_PROFILE_KIND:-network_stat}" "$1" "${2:-1}" \
        >> "$NETWORK_COLLECTOR_PROFILE_FILE" 2>/dev/null || true
}

_network_stat_profile_now_us() {
    [[ "${NETWORK_COLLECTOR_PROFILE_FORCE_DATE:-0}" == 1 ]] && return 1
    local value="" seconds fraction
    if [[ "${NETWORK_COLLECTOR_PROFILE_FORCE_UPTIME:-0}" != 1 ]]; then
        value="${EPOCHREALTIME:-}"
        if [[ "$value" =~ ^([0-9]+)\.([0-9]+)$ ]]; then
            seconds="${BASH_REMATCH[1]}"
            fraction="${BASH_REMATCH[2]}000000"
            fraction="${fraction:0:6}"
            _NETWORK_STAT_PROFILE_NOW_US=$((10#$seconds * 1000000 + 10#$fraction))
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
    _NETWORK_STAT_PROFILE_NOW_US=$((10#$seconds * 1000000 + 10#$fraction * 10000))
}

_network_stat_profile_timing() {
    local metric="$1" start="$2" end="$3"
    [[ "$start" =~ ^[0-9]+$ && "$end" =~ ^[0-9]+$ ]] || return 0
    (( end >= start )) || return 0
    _network_stat_profile_event "$metric" "$((end - start))"
}


_get_network_stat_unlocked() {
    local state_file="$1"
    local proc_net_dev="${2:-/proc/net/dev}"
    local proc_uptime="${3:-/proc/uptime}"
    local sys_class_net="${4:-/sys/class/net}"
    local total_state_file="${5:-${state_file}.totals}"
    local boot_id_file="${6:-/proc/sys/kernel/random/boot_id}"
    local persist_across_reboots="${7:-0}"
    local baseline_lock_held="${8:-0}"
    local prev_up=0 prev_down=0 prev_time_cs='' prev_signature='' have_previous=0 have_previous_time=0
    local result cd cu sd su state_tmp total_state_tmp="" now_cs uptime uptime_seconds uptime_fraction sample_ready=0 speed_ready=0 valid_interface_count=0
    local sample_ready_json=false speed_ready_json=false
    local iface_path iface ifindex iflink line counters rx tx selected_filter=0
    local interface_signature current_signature signature_prefix iface_name insert_at
    local total_down=0 total_up=0 totals_state_valid=0 total_display_down=0 total_display_up=0 totals_state_changed=0
    local boot_id='unknown' stored_boot_id='unknown'
    local record field1 field2 field3 field4 iface_key delta_rx delta_tx previous_rx previous_tx current_ifindex
    local -a dev_fields=() active_interface_names=() sorted_interface_names=()
    local -A counted_interfaces=() active_interfaces=() current_interface_rx=() current_interface_tx=() current_interface_ifindex=()
    local -A tracked_interface_name=() tracked_interface_ifindex=() tracked_interface_rx=() tracked_interface_tx=()
    local profile_enabled=0 profile_total_start='' profile_stage_start='' profile_stage_end='' profile_substage_start='' profile_substage_end=''
    if _network_stat_profile_enabled; then
        profile_enabled=1
        _network_stat_profile_event network_stat_refresh 1
        _network_stat_profile_now_us && profile_total_start="$_NETWORK_STAT_PROFILE_NOW_US"
    fi

    # The first sample establishes a rate baseline only. Without a previous
    # sample, a byte delta cannot be converted into a meaningful speed and
    # could create a huge one-frame spike in the UI after login/runtime reset.
    if (( profile_enabled )); then _network_stat_profile_now_us && profile_stage_start="$_NETWORK_STAT_PROFILE_NOW_US"; fi
    if [[ -f "$state_file" ]]; then
        read -r prev_up prev_down prev_time_cs prev_signature < "$state_file" || true
        if [[ "$prev_up" =~ ^[0-9]+$ && "$prev_down" =~ ^[0-9]+$ ]]; then
            have_previous=1
            if [[ "${prev_time_cs:-}" =~ ^[0-9]+$ ]]; then
                have_previous_time=1
            fi
        else
            prev_up=0
            prev_down=0
            prev_time_cs=''
            prev_signature=''
        fi
    fi

    if [[ -r "$boot_id_file" ]] && IFS= read -r boot_id < "$boot_id_file" \
            && [[ "$boot_id" =~ ^[a-fA-F0-9-]+$ ]]; then
        : # A stable boot identity lets us distinguish a reboot from a large counter increment.
    else
        boot_id='unknown'
    fi

    if (( profile_enabled )); then
        _network_stat_profile_now_us && profile_stage_end="$_NETWORK_STAT_PROFILE_NOW_US"
        _network_stat_profile_timing network_stat_state_read_us "$profile_stage_start" "$profile_stage_end"
    fi
    if [[ ! -r "$proc_net_dev" ]]; then
        printf '{"down":"0 B","up":"0 B","speed_down":"0 B/s","speed_up":"0 B/s","sample_ready":false,"speed_ready":false}'
        return 0
    fi

    # `/proc/net/dev` includes virtual interfaces as well as physical/network
    # device interfaces. Summing both sides of a VPN, bridge or container link
    # can count the same payload more than once (for example tun0 + wlan0).
    # Prefer device-backed leaf interfaces: an exposed hardware/virtual NIC has
    # a `device` link and usually ifindex == iflink. If sysfs is unavailable or
    # exposes no such interface (minimal containers), retain the old non-lo
    # aggregation so network stats remain useful in restricted environments.
    if (( profile_enabled )); then _network_stat_profile_now_us && profile_stage_start="$_NETWORK_STAT_PROFILE_NOW_US"; fi
    if [[ -d "$sys_class_net" ]]; then
        for iface_path in "$sys_class_net"/*; do
            [[ -e "$iface_path" ]] || continue
            iface="${iface_path##*/}"
            [[ "$iface" != "lo" && -e "$iface_path/device" ]] || continue
            ifindex=""; iflink=""
            IFS= read -r ifindex < "$iface_path/ifindex" 2>/dev/null || true
            IFS= read -r iflink < "$iface_path/iflink" 2>/dev/null || true
            if [[ "$ifindex" =~ ^[0-9]+$ && "$iflink" =~ ^[0-9]+$ && "$ifindex" == "$iflink" ]]; then
                counted_interfaces["$iface"]="$ifindex"
            fi
        done
        if ((${#counted_interfaces[@]} > 0)); then
            selected_filter=1
        fi
    fi
    if (( profile_enabled )); then
        _network_stat_profile_now_us && profile_stage_end="$_NETWORK_STAT_PROFILE_NOW_US"
        _network_stat_profile_timing network_stat_sysfs_scan_us "$profile_stage_start" "$profile_stage_end"
        _network_stat_profile_event network_stat_device_interfaces "${#counted_interfaces[@]}"
        _network_stat_profile_now_us && profile_stage_start="$_NETWORK_STAT_PROFILE_NOW_US"
    fi

    cd=0
    cu=0
    local netdev_line_count=0
    while IFS= read -r line; do
        netdev_line_count=$((netdev_line_count + 1))
        [[ "$line" == *:* ]] || continue
        iface="${line%%:*}"
        iface="${iface//[[:space:]]/}"
        [[ -n "$iface" && "$iface" != "lo" ]] || continue
        if (( selected_filter )) && [[ -z "${counted_interfaces[$iface]+present}" ]]; then
            continue
        fi
        counters="${line#*:}"
        read -r -a dev_fields <<< "$counters"
        ((${#dev_fields[@]} >= 9)) || continue
        rx="${dev_fields[0]}"
        tx="${dev_fields[8]}"
        [[ "$rx" =~ ^[0-9]+$ && "$tx" =~ ^[0-9]+$ ]] || continue
        if [[ -z "${active_interfaces[$iface]+present}" ]]; then
            active_interfaces["$iface"]=1
            active_interface_names+=("$iface")
            valid_interface_count=$((valid_interface_count + 1))
        fi
        current_interface_rx["$iface"]="$rx"
        current_interface_tx["$iface"]="$tx"
        current_ifindex="${counted_interfaces[$iface]:-}"
        if [[ ! "$current_ifindex" =~ ^[0-9]+$ ]]; then
            current_ifindex='unknown'
            if [[ -r "$sys_class_net/$iface/ifindex" ]] \
                    && IFS= read -r ifindex < "$sys_class_net/$iface/ifindex" \
                    && [[ "$ifindex" =~ ^[0-9]+$ ]]; then
                current_ifindex="$ifindex"
            fi
        fi
        current_interface_ifindex["$iface"]="$current_ifindex"
        cd=$((cd + 10#$rx))
        cu=$((cu + 10#$tx))
    done < "$proc_net_dev"
    if (( profile_enabled )); then
        _network_stat_profile_now_us && profile_stage_end="$_NETWORK_STAT_PROFILE_NOW_US"
        _network_stat_profile_timing network_stat_proc_net_dev_scan_us "$profile_stage_start" "$profile_stage_end"
        _network_stat_profile_event network_stat_netdev_lines "$netdev_line_count"
        _network_stat_profile_event network_stat_valid_interfaces "$valid_interface_count"
        _network_stat_profile_now_us && profile_stage_start="$_NETWORK_STAT_PROFILE_NOW_US"
    fi

    # Store the identity of the interfaces included in this sample alongside
    # the aggregate counters. When the active interface set changes (for
    # example, switching from Ethernet to Wi-Fi), cumulative counters from two
    # different sets are not comparable and could create a false speed spike.
    if (( profile_enabled )); then _network_stat_profile_now_us && profile_substage_start="$_NETWORK_STAT_PROFILE_NOW_US"; fi
    if (( selected_filter )); then signature_prefix='device:'; else signature_prefix='fallback:'; fi
    if ((${#active_interface_names[@]} > 0)); then
        # Sort names in-process so merely changing /proc/net/dev display order
        # does not reset the rate baseline, without spawning another utility on
        # every poll. Interface counts are small, so insertion sort is enough.
        sorted_interface_names=()
        for iface_name in "${active_interface_names[@]}"; do
            insert_at=${#sorted_interface_names[@]}
            while (( insert_at > 0 )) && [[ "${sorted_interface_names[insert_at-1]}" > "$iface_name" ]]; do
                sorted_interface_names[insert_at]="${sorted_interface_names[insert_at-1]}"
                insert_at=$((insert_at - 1))
            done
            sorted_interface_names[insert_at]="$iface_name"
        done
        interface_signature=''
        for iface_name in "${sorted_interface_names[@]}"; do
            # Interface names can be reused after a device is removed and a
            # different device appears under the same name. Include ifindex
            # so unrelated counters never share a speed-delta baseline.
            interface_signature+="${#iface_name}:$iface_name@${current_interface_ifindex[$iface_name]};"
        done
    else
        interface_signature=''
    fi
    current_signature="${signature_prefix}${interface_signature}"
    (( valid_interface_count > 0 )) && sample_ready=1
    if (( profile_enabled )); then
        _network_stat_profile_now_us && profile_substage_end="$_NETWORK_STAT_PROFILE_NOW_US"
        _network_stat_profile_timing network_stat_signature_us "$profile_substage_start" "$profile_substage_end"
        _network_stat_profile_now_us && profile_substage_start="$_NETWORK_STAT_PROFILE_NOW_US"
    fi

    # `/proc/net/dev` counters are per-interface counters, not durable totals:
    # they can reset when a device/driver is restarted or the machine reboots.
    # Keep a small per-interface baseline and accumulate only new deltas in
    # XDG_STATE_HOME. This preserves totals across interface changes and
    # restarts without double-counting traffic on interfaces that were already
    # observed. If a counter moves backwards, treat that direction as a reset
    # and add the new counter value; bytes between the last poll and the reset
    # cannot be recovered from kernel counters.
    if (( profile_enabled )); then _network_stat_profile_now_us && profile_substage_start="$_NETWORK_STAT_PROFILE_NOW_US"; fi
    if [[ -r "$total_state_file" ]]; then
        while IFS=' ' read -r record field1 field2 field3 field4 || [[ -n "$record${field1}${field2}${field3}${field4}" ]]; do
            case "$record" in
                v2)
                    if [[ "$field1" =~ ^[0-9]+$ && "$field2" =~ ^[0-9]+$ \
                            && ( "$field3" =~ ^[a-fA-F0-9-]+$ || "$field3" == unknown ) ]]; then
                        total_down="$field1"
                        total_up="$field2"
                        stored_boot_id="$field3"
                        totals_state_valid=1
                    fi
                    ;;
                v1)
                    if [[ "$field1" =~ ^[0-9]+$ && "$field2" =~ ^[0-9]+$ ]]; then
                        total_down="$field1"
                        total_up="$field2"
                        stored_boot_id='unknown'
                        totals_state_valid=1
                    fi
                    ;;
                iface)
                    if [[ "$field2" =~ ^[0-9]+$|^unknown$ ]] \
                            && [[ "$field3" =~ ^[0-9]+$ && "$field4" =~ ^[0-9]+$ ]]; then
                        if [[ "$field2" =~ ^[0-9]+$ ]]; then
                            iface_key="ifindex:${field2}"
                        else
                            iface_key="name:${field1}"
                        fi
                        tracked_interface_name["$iface_key"]="$field1"
                        tracked_interface_ifindex["$iface_key"]="$field2"
                        tracked_interface_rx["$iface_key"]="$field3"
                        tracked_interface_tx["$iface_key"]="$field4"
                    fi
                    ;;
            esac
        done < "$total_state_file"
    fi
    if (( profile_enabled )); then
        _network_stat_profile_now_us && profile_substage_end="$_NETWORK_STAT_PROFILE_NOW_US"
        _network_stat_profile_timing network_stat_totals_read_us "$profile_substage_start" "$profile_substage_end"
        _network_stat_profile_now_us && profile_substage_start="$_NETWORK_STAT_PROFILE_NOW_US"
    fi

    if (( totals_state_valid )); then
        if [[ "$boot_id" != unknown && "$boot_id" != "$stored_boot_id" ]]; then
            # A new kernel boot resets every interface counter and monotonic
            # uptime. Keep the accumulated total only when the user opted in
            # to cross-boot persistence; otherwise start a fresh boot total.
            # In both modes discard per-interface and rate baselines so a new
            # uptime/counter cannot create a false speed spike.
            if [[ "$persist_across_reboots" != "1" ]]; then
                total_down=0
                total_up=0
                totals_state_changed=1
            fi
            have_previous=0
            have_previous_time=0
            prev_signature=''
            tracked_interface_name=()
            tracked_interface_ifindex=()
            tracked_interface_rx=()
            tracked_interface_tx=()
            totals_state_changed=1
        fi
        if (( sample_ready )); then
            for iface_name in "${active_interface_names[@]}"; do
                current_ifindex="${current_interface_ifindex[$iface_name]}"
                if [[ "$current_ifindex" =~ ^[0-9]+$ ]]; then
                    # ifindex is stable when an interface is renamed; using
                    # the display name here would seed the same counters again.
                    iface_key="ifindex:${current_ifindex}"
                else
                    iface_key="name:${iface_name}"
                fi
                rx="${current_interface_rx[$iface_name]}"
                tx="${current_interface_tx[$iface_name]}"
                previous_rx="${tracked_interface_rx[$iface_key]:-}"
                previous_tx="${tracked_interface_tx[$iface_key]:-}"
                if [[ "$previous_rx" =~ ^[0-9]+$ && "$previous_tx" =~ ^[0-9]+$ ]]; then
                    [[ "$rx" == "$previous_rx" && "$tx" == "$previous_tx" ]] || totals_state_changed=1
                    if (( 10#$rx >= 10#$previous_rx )); then
                        delta_rx=$((10#$rx - 10#$previous_rx))
                    else
                        delta_rx=$((10#$rx))
                    fi
                    if (( 10#$tx >= 10#$previous_tx )); then
                        delta_tx=$((10#$tx - 10#$previous_tx))
                    else
                        delta_tx=$((10#$tx))
                    fi
                else
                    # A newly observed interface contributes its current
                    # since-up counters once, then only deltas are accumulated.
                    totals_state_changed=1
                    delta_rx=$((10#$rx))
                    delta_tx=$((10#$tx))
                fi
                total_down=$((10#$total_down + delta_rx))
                total_up=$((10#$total_up + delta_tx))
                tracked_interface_name["$iface_key"]="$iface_name"
                tracked_interface_ifindex["$iface_key"]="$current_ifindex"
                tracked_interface_rx["$iface_key"]="$rx"
                tracked_interface_tx["$iface_key"]="$tx"
            done
        fi
    else
        # Upgrade path: seed the durable accumulator from the counters visible
        # on the first v1 sample so the display does not jump to zero.
        totals_state_changed=1
        total_down="$cd"
        total_up="$cu"
        for iface_name in "${active_interface_names[@]}"; do
            current_ifindex="${current_interface_ifindex[$iface_name]}"
            if [[ "$current_ifindex" =~ ^[0-9]+$ ]]; then
                iface_key="ifindex:${current_ifindex}"
            else
                iface_key="name:${iface_name}"
            fi
            tracked_interface_name["$iface_key"]="$iface_name"
            tracked_interface_ifindex["$iface_key"]="$current_ifindex"
            tracked_interface_rx["$iface_key"]="${current_interface_rx[$iface_name]}"
            tracked_interface_tx["$iface_key"]="${current_interface_tx[$iface_name]}"
        done
    fi
    total_display_down="$total_down"
    total_display_up="$total_up"
    if (( profile_enabled )); then
        _network_stat_profile_now_us && profile_substage_end="$_NETWORK_STAT_PROFILE_NOW_US"
        _network_stat_profile_timing network_stat_totals_apply_us "$profile_substage_start" "$profile_substage_end"
    fi

    # Commit cumulative totals atomically. The locked default reuses one
    # deterministic sibling temp pathname before the atomic rename; it never
    # writes the durable totals file in place. The public wrapper holds the
    # same exclusive flock for every totals reader/writer and creates files
    # under umask 077. Unlocked/direct helper calls always retain random mktemp.
    if (( profile_enabled )); then _network_stat_profile_now_us && profile_substage_start="$_NETWORK_STAT_PROFILE_NOW_US"; fi
    if (( sample_ready && totals_state_changed )); then
        local totals_temp_mode="${NETWORK_STAT_TOTALS_TEMP_MODE:-reuse}"
        if [[ "$baseline_lock_held" == "1" && "$totals_temp_mode" == "reuse" ]]; then
            local reusable_total_tmp="${total_state_file}.tmp-reuse-v1"
            if [[ ! -L "$reusable_total_tmp" &&                   ( ! -e "$reusable_total_tmp" || ( -f "$reusable_total_tmp" && -O "$reusable_total_tmp" ) ) ]]; then
                total_state_tmp="$reusable_total_tmp"
                if (( profile_enabled )); then _network_stat_profile_event network_stat_totals_reuse_temp 1; fi
            fi
        fi
        if [[ -z "$total_state_tmp" ]]; then
            if (( profile_enabled )); then _network_stat_profile_event exec_mktemp_totals 1; fi
            total_state_tmp="$(mktemp "${total_state_file}.tmp.XXXXXX" 2>/dev/null)" || total_state_tmp=""
        fi
        if [[ -n "$total_state_tmp" ]]; then
            if {
                printf 'v2 %s %s %s\n' "$total_down" "$total_up" "$boot_id"
                for iface_key in "${!tracked_interface_rx[@]}"; do
                    printf 'iface %s %s %s %s\n' \
                        "${tracked_interface_name[$iface_key]}" \
                        "${tracked_interface_ifindex[$iface_key]}" \
                        "${tracked_interface_rx[$iface_key]}" \
                        "${tracked_interface_tx[$iface_key]}"
                done
            } > "$total_state_tmp" && {
                if (( profile_enabled )); then _network_stat_profile_event exec_mv_totals 1; fi
                mv -f -- "$total_state_tmp" "$total_state_file"
            }; then
                :
            else
                if (( profile_enabled )); then _network_stat_profile_event exec_rm_totals 1; fi
                rm -f -- "$total_state_tmp"
            fi
        fi
    fi
    if (( profile_enabled )); then
        _network_stat_profile_now_us && profile_substage_end="$_NETWORK_STAT_PROFILE_NOW_US"
        _network_stat_profile_timing network_stat_totals_publish_us "$profile_substage_start" "$profile_substage_end"
        _network_stat_profile_now_us && profile_substage_start="$_NETWORK_STAT_PROFILE_NOW_US"
    fi

    # `speed_*` must be a rate, not a raw byte delta: the monitor interval is
    # user-configurable (200 ms to 10 s). Use /proc/uptime centiseconds, which
    # is monotonic and avoids wall-clock adjustments and date's 1-second floor.
    if (( profile_enabled )); then _network_stat_profile_now_us && profile_substage_start="$_NETWORK_STAT_PROFILE_NOW_US"; fi
    if IFS=' ' read -r uptime _ < "$proc_uptime" 2>/dev/null && [[ "$uptime" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
        uptime_seconds="${uptime%%.*}"
        if [[ "$uptime" == *.* ]]; then
            uptime_fraction="${uptime#*.}00"
            uptime_fraction="${uptime_fraction:0:2}"
        else
            uptime_fraction='00'
        fi
        [[ "$uptime_seconds" =~ ^[0-9]+$ && "$uptime_fraction" =~ ^[0-9]{2}$ ]] && \
            now_cs=$((10#$uptime_seconds * 100 + 10#$uptime_fraction))
    fi
    [[ "${now_cs:-}" =~ ^[0-9]+$ ]] || now_cs=''

    sd=0
    su=0
    if (( have_previous && have_previous_time )) && [[ "$now_cs" =~ ^[0-9]+$ && "$prev_signature" == "$current_signature" ]]; then
        # Convert delta bytes / elapsed centiseconds into bytes per second.
        # These counters have been validated as decimal integers; Bash arithmetic
        # avoids launching a second AWK process on every network poll.
        # Counter resets and non-positive elapsed time produce a safe zero.
        local elapsed_cs delta_down delta_up
        elapsed_cs=$((10#$now_cs - 10#$prev_time_cs))
        delta_down=$((10#$cd - 10#$prev_down))
        delta_up=$((10#$cu - 10#$prev_up))
        if (( elapsed_cs > 0 && delta_down >= 0 && delta_up >= 0 )); then
            sd=$((delta_down * 100 / elapsed_cs))
            su=$((delta_up * 100 / elapsed_cs))
            speed_ready=1
        fi
    fi
    if (( profile_enabled )); then
        _network_stat_profile_now_us && profile_substage_end="$_NETWORK_STAT_PROFILE_NOW_US"
        _network_stat_profile_timing network_stat_rate_calculation_us "$profile_substage_start" "$profile_substage_end"
    fi

    if (( profile_enabled )); then _network_stat_profile_now_us && profile_substage_start="$_NETWORK_STAT_PROFILE_NOW_US"; fi
    local -a formatted_bytes=()
    format_bytes_batch_values "$total_display_down" "$total_display_up" "$sd" "$su"
    formatted_bytes=("${FORMATTED_BYTES_BATCH[@]}")
    # All four inputs are integers produced from validated proc counters. If
    # the formatter unexpectedly returns fewer lines, keep the JSON safe.
    while ((${#formatted_bytes[@]} < 4)); do formatted_bytes+=("0 B"); done
    if (( profile_enabled )); then
        _network_stat_profile_now_us && profile_substage_end="$_NETWORK_STAT_PROFILE_NOW_US"
        _network_stat_profile_timing network_stat_byte_format_us "$profile_substage_start" "$profile_substage_end"
        _network_stat_profile_now_us && profile_stage_end="$_NETWORK_STAT_PROFILE_NOW_US"
        _network_stat_profile_timing network_stat_calculate_format_us "$profile_stage_start" "$profile_stage_end"
        _network_stat_profile_now_us && profile_stage_start="$_NETWORK_STAT_PROFILE_NOW_US"
    fi
    # Avoid two command substitutions in the hot path. Each substitution
    # forks a Bash subshell merely to turn a 0/1 flag into a JSON boolean.
    # These strings preserve the exact JSON types without spawning either.
    if (( sample_ready == 1 )); then sample_ready_json=true; fi
    if (( speed_ready == 1 )); then speed_ready_json=true; fi
    printf '{"down":"%s","up":"%s","speed_down":"%s/s","speed_up":"%s/s","sample_ready":%s,"speed_ready":%s}' \
        "${formatted_bytes[0]}" \
        "${formatted_bytes[1]}" \
        "${formatted_bytes[2]}" \
        "${formatted_bytes[3]}" \
        "$sample_ready_json" \
        "$speed_ready_json"
    if (( profile_enabled )); then
        _network_stat_profile_now_us && profile_substage_end="$_NETWORK_STAT_PROFILE_NOW_US"
        _network_stat_profile_timing network_stat_json_output_us "$profile_stage_start" "$profile_substage_end"
        _network_stat_profile_now_us && profile_substage_start="$_NETWORK_STAT_PROFILE_NOW_US"
    fi

    # The per-poll rate baseline is ephemeral (unlike cumulative totals above).
    # When get_network_stat holds the shared totals lock, readers and writers
    # are already serialized, so a direct write avoids a redundant mktemp+mv
    # pair. If the write fails, or this helper is called without that lock,
    # retain the atomic replacement path for safe compatibility.
    if [[ "$baseline_lock_held" == "1" ]] && \
            printf '%s %s %s %s\n' "$cu" "$cd" "${now_cs:--}" "$current_signature" > "$state_file"; then
        if (( profile_enabled )); then _network_stat_profile_event network_stat_baseline_direct_publish 1; fi
    else
        if (( profile_enabled )); then _network_stat_profile_event exec_mktemp 1; fi
        state_tmp="$(mktemp "${state_file}.tmp.XXXXXX" 2>/dev/null)" || state_tmp=""
        if [[ -n "$state_tmp" ]]; then
            if printf '%s %s %s %s\n' "$cu" "$cd" "${now_cs:--}" "$current_signature" > "$state_tmp"; then
                if (( profile_enabled )); then _network_stat_profile_event exec_mv 1; fi
                mv -f -- "$state_tmp" "$state_file" || { if (( profile_enabled )); then _network_stat_profile_event exec_rm 1; fi; rm -f -- "$state_tmp"; }
            else
                if (( profile_enabled )); then _network_stat_profile_event exec_rm 1; fi
                rm -f -- "$state_tmp"
            fi
        else
            # Retain legacy behaviour if the state directory cannot create a temp file.
            printf '%s %s %s %s\n' "$cu" "$cd" "${now_cs:--}" "$current_signature" > "$state_file"
        fi
    fi
    if (( profile_enabled )); then
        _network_stat_profile_now_us && profile_substage_end="$_NETWORK_STAT_PROFILE_NOW_US"
        _network_stat_profile_timing network_stat_baseline_publish_us "$profile_substage_start" "$profile_substage_end"
        _network_stat_profile_now_us && profile_stage_end="$_NETWORK_STAT_PROFILE_NOW_US"
        _network_stat_profile_timing network_stat_state_publish_us "$profile_stage_start" "$profile_stage_end"
        _network_stat_profile_now_us && profile_stage_end="$_NETWORK_STAT_PROFILE_NOW_US"
        _network_stat_profile_timing network_stat_refresh_total_us "$profile_total_start" "$profile_stage_end"
    fi
}

get_network_stat() {
    local state_file="${1:-}"
    local proc_net_dev="${2:-/proc/net/dev}"
    local proc_uptime="${3:-/proc/uptime}"
    local sys_class_net="${4:-/sys/class/net}"
    local total_state_file="${5:-${state_file}.totals}"
    local boot_id_file="${6:-/proc/sys/kernel/random/boot_id}"
    local persist_across_reboots="${7:-0}"
    local profile_enabled=0
    [[ -n "${NETWORK_COLLECTOR_PROFILE_FILE:-}" && -n "${NETWORK_COLLECTOR_PROFILE_RUN_ID:-}" ]] && profile_enabled=1

    # The counters, per-poll rate baseline and durable total update form one
    # sample. Lock the persistent total path so even separate desktop sessions
    # for the same user cannot lose cumulative increments.
    if command -v flock >/dev/null 2>&1 && [[ -n "$state_file" ]]; then
        if (( profile_enabled )); then _network_stat_profile_event exec_flock 1; fi
        (
            # Lock files created on the hot path must be private from the start;
            # the default umask inside this subshell makes new files mode 0600
            # without spawning chmod on every statistics poll. Existing lock
            # files from previous versions were already hardened to 0600.
            umask 077
            exec 9>>"${total_state_file}.lock" || exit 1
            flock -x 9 || exit 1
            _get_network_stat_unlocked "$state_file" "$proc_net_dev" "$proc_uptime" "$sys_class_net" "$total_state_file" "$boot_id_file" "$persist_across_reboots" 1
        )
    else
        _get_network_stat_unlocked "$state_file" "$proc_net_dev" "$proc_uptime" "$sys_class_net" "$total_state_file" "$boot_id_file" "$persist_across_reboots" 0
    fi
}
