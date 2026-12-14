#!/bin/bash

# Resolve the sibling library path with Bash parameter expansion only.
TOP_APPS_SCRIPT_PATH="${BASH_SOURCE[0]}"
TOP_APPS_SCRIPT_DIR="${TOP_APPS_SCRIPT_PATH%/*}"
[[ "$TOP_APPS_SCRIPT_DIR" != "$TOP_APPS_SCRIPT_PATH" ]] || TOP_APPS_SCRIPT_DIR=.
source "$TOP_APPS_SCRIPT_DIR/../cpu_stats.d/common.sh"


# Optional, opt-in profiling hooks used only by scripts/diagnostics/profile-top-apps-cpu.
# They are inert during normal System Monitor polling unless TOP_APPS_PROFILE_FILE
# and TOP_APPS_PROFILE_RUN_ID are explicitly provided by that diagnostic.
_top_apps_profile_enabled() {
    [[ -n "${TOP_APPS_PROFILE_FILE:-}" && -n "${TOP_APPS_PROFILE_RUN_ID:-}" ]]
}

_top_apps_profile_clock() {
    local output_var="${1:-}" seconds fraction timestamp value centiseconds
    _top_apps_profile_enabled || return 0
    [[ -n "$output_var" && "$output_var" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]] || return 0

    # A date subprocess at every profiling boundary can dominate a hot poll.
    # In whole-call-only mode, retain only the two outer timing reads.
    if [[ "${TOP_APPS_PROFILE_WHOLE_CALL_ONLY:-0}" == 1 && \
          "$output_var" != profile_total_start && "$output_var" != profile_total_end ]]; then
        return 0
    fi

    # Bash 5 exposes EPOCHREALTIME as a builtin variable. Prefer it when
    # available; it provides microsecond resolution without a subprocess.
    if [[ "${TOP_APPS_PROFILE_FORCE_DATE:-0}" != 1 && \
          "${TOP_APPS_PROFILE_FORCE_UPTIME:-0}" != 1 && \
          "${EPOCHREALTIME:-}" =~ ^[0-9]+\.[0-9]+$ ]]; then
        IFS='.' read -r seconds fraction <<< "$EPOCHREALTIME"
        fraction="${fraction}000000"
        fraction="${fraction:0:6}"
        [[ "$seconds" =~ ^[0-9]+$ && "$fraction" =~ ^[0-9]{6}$ ]] || return 0
        printf -v "$output_var" '%s' "$((10#$seconds * 1000000 + 10#$fraction))"
        return 0
    fi

    # Older Bash lacks EPOCHREALTIME. /proc/uptime is monotonic and has 10ms
    # resolution, which is sufficient for the millisecond-scale RAM stages
    # and avoids launching date inside the collector's hot path.
    if [[ "${TOP_APPS_PROFILE_FORCE_DATE:-0}" != 1 ]] && \
            IFS=' ' read -r value _ < "${TOP_APPS_PROFILE_UPTIME:-/proc/uptime}" 2>/dev/null && \
            [[ "$value" =~ ^([0-9]+)\.([0-9]+)$ ]]; then
        seconds="${BASH_REMATCH[1]}"
        fraction="${BASH_REMATCH[2]}00"
        fraction="${fraction:0:2}"
        centiseconds=$((10#$seconds * 100 + 10#$fraction))
        printf -v "$output_var" '%s' "$((centiseconds * 10000))"
        return 0
    fi

    # GNU date remains a last-resort compatibility clock when procfs timing
    # is unavailable or explicitly forced by the diagnostic compatibility test.
    # The caller disables internal timings for this fallback to avoid distortion.
    _top_apps_profile_exec date
    timestamp="$(date +%s%N 2>/dev/null)" || return 0
    [[ "$timestamp" =~ ^[0-9]{19}$ ]] || return 0
    printf -v "$output_var" '%s' "$((10#$timestamp / 1000))"
}

_top_apps_profile_record() {
    _top_apps_profile_enabled || return 0
    printf '%s\t%s\t%s\n' "$TOP_APPS_PROFILE_RUN_ID" "$1" "$2" >> "$TOP_APPS_PROFILE_FILE" 2>/dev/null || true
}

_top_apps_profile_exec() {
    _top_apps_profile_record "exec_$1" 1
}

# Create a private temporary file without spawning mktemp. The caller chooses
# a per-snapshot unpredictable path under XDG_RUNTIME_DIR (or /tmp fallback),
# and noclobber makes creation exclusive so stale files or symlinks are never
# overwritten. get_process_snapshot sets umask 077 before reaching this helper.
_top_apps_create_private_temp_file() {
    local path="${1:-}" had_noclobber=0 status=0
    [[ -n "$path" ]] || return 1
    [[ -o noclobber ]] && had_noclobber=1
    set -o noclobber
    : > "$path" 2>/dev/null || status=$?
    (( had_noclobber )) || set +o noclobber
    return "$status"
}

# Process command lines are only needed for plausible IDE roots. Reading just
# these few /proc/<pid>/cmdline files keeps CPU polling cheaper than adding the
# full args column for every process to `ps` output. The NUL-separated argv is
# converted to a space-separated string suitable for the TSV metadata column.
is_ide_process_candidate() {
    case "${1,,}" in
        java|javaw|goland|goland.sh|phpstorm|phpstorm.sh|pycharm|pycharm.sh|\
        webstorm|webstorm.sh|clion|clion.sh|datagrip|datagrip.sh|rider|rider.sh|\
        rustrover|rustrover.sh|rubymine|rubymine.sh|idea|idea.sh|\
        code|code-insiders|codium|eclipse|netbeans|sublime_text|zed) return 0 ;;
        *) return 1 ;;
    esac
}

read_process_cmdline() {
    local file="${1:-}" output_var="${2:-}" arg cmdline_value=''
    if [[ -n "$output_var" && ! "$output_var" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then
        return 2
    fi
    if [[ -r "$file" ]]; then
        while IFS= read -r -d '' arg; do
            [[ -n "$cmdline_value" ]] && cmdline_value+=' '
            cmdline_value+="$arg"
        done < "$file"
    fi
    cmdline_value="${cmdline_value//$'\t'/ }"
    cmdline_value="${cmdline_value//$'\r'/ }"
    cmdline_value="${cmdline_value//$'\n'/ }"
    # Keep the stdout API for older callers, while allowing the per-process
    # collector to avoid a command-substitution subshell for IDE candidates.
    if [[ -n "$output_var" ]]; then
        printf -v "$output_var" '%s' "$cmdline_value"
    else
        printf '%s' "$cmdline_value"
    fi
}

# Build a full process snapshot as TSV: comm, CPU %, RSS KiB, PID, PPID,
# optionally followed by a root process command line for IDE attribution.
# Keep PPID so helper descendants can be assigned to their owning application.
calculate_process_cpu_snapshot() {
    local previous_file="$1" current_file="$2" now_cs="$3" clk_tck="$4"
    awk -F '\t' -v now_cs="$now_cs" -v clk_tck="$clk_tck" '
        FILENAME == ARGV[1] {
            if ($1 == "T") previous_cs = $2 + 0
            else if ($1 == "P") {
                previous_start[$2] = $3
                previous_ticks[$2] = $4 + 0
            }
            next
        }
        NF >= 6 {
            name = $1
            ticks = $2 + 0
            rss = $3 + 0
            pid = $4
            ppid = $5
            start = $6
            cpu = 0
            elapsed_cs = now_cs - previous_cs
            if (previous_cs >= 0 && elapsed_cs > 0) {
                if ((pid in previous_start) && previous_start[pid] == start) {
                    delta = ticks - previous_ticks[pid]
                    if (delta >= 0) cpu = delta * 10000 / (clk_tck * elapsed_cs)
                } else if (start ~ /^[0-9]+$/ && clk_tck > 0 && (start * 100 / clk_tck) >= previous_cs) {
                    # This PID started during the interval, so its current
                    # utime+stime ticks all belong to this sample. Previously
                    # new compiler workers were forced to 0% until the next
                    # poll, pushing their first-interval work into the
                    # synthetic system remainder row.
                    cpu = ticks * 10000 / (clk_tck * elapsed_cs)
                }
            }
            cgroup = ($7 == "" ? "-" : $7)
            cmdline = ($8 == "" ? "-" : $8)
            # Keep a stable seven-column CPU snapshot so cgroup attribution
            # works even when a process has no command-line metadata.
            printf "%s\t%.4f\t%.0f\t%s\t%s\t%s\t%s\n", name, cpu, rss, pid, ppid, cgroup, cmdline
        }
    ' "$previous_file" "$current_file"
}
# Convert aggregate CPU counters to a percentage without spawning AWK on
# every poll. Keep four decimal places as an integer scaled by 10,000, and
# round to the nearest value to match printf("%.4f") in the previous code.
calculate_system_load_percent() {
    local previous_busy="${1:-}" previous_total="${2:-}"
    local current_busy="${3:-}" current_total="${4:-}"
    local output_var="${5:-}" delta_busy delta_total scaled formatted_value='0.0000'

    if [[ "$previous_busy" =~ ^[0-9]+$ && "$previous_total" =~ ^[0-9]+$ && \
          "$current_busy" =~ ^[0-9]+$ && "$current_total" =~ ^[0-9]+$ ]]; then
        delta_total=$((10#$current_total - 10#$previous_total))
        delta_busy=$((10#$current_busy - 10#$previous_busy))
        if (( delta_total > 0 && delta_busy >= 0 )); then
            # percentage * 10,000 = delta_busy * 1,000,000 / delta_total.
            # Linux CPU counters advance slowly enough that this product is safe
            # in signed 64-bit Bash arithmetic for realistic sampling intervals.
            scaled=$(( (delta_busy * 1000000 + delta_total / 2) / delta_total ))
            (( scaled > 1000000 )) && scaled=1000000
            printf -v formatted_value '%d.%04d' "$((scaled / 10000))" "$((scaled % 10000))"
        fi
    fi

    # Preserve the historical stdout API, but allow hot-path callers to receive
    # the result directly without a command-substitution subshell.
    if [[ -n "$output_var" ]]; then
        [[ "$output_var" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]] || return 2
        printf -v "$output_var" '%s' "$formatted_value"
    else
        printf '%s' "$formatted_value"
    fi
}

# Scan the `ps` inventory and read each process stat file inside one AWK pass.
# This keeps the per-PID loop out of Bash (hundreds of `read`/redirection cycles
# on busy desktops) and computes interval CPU directly, so the intermediate
# current-snapshot file and its second AWK pass are unnecessary.
calculate_process_cpu_snapshot_from_ps() {
    local previous_file="$1" now_cs="$2" clk_tck="$3" proc_root="$4"
    local next_state="$5" profile_file="${6:-}" profile_run_id="${7:-}" ps_has_cgroup="${8:-1}"

    awk -v previous_file="$previous_file" -v now_cs="$now_cs" \
        -v clk_tck="$clk_tck" -v proc_root="$proc_root" \
        -v next_state="$next_state" -v profile_file="$profile_file" \
        -v profile_run_id="$profile_run_id" -v ps_has_cgroup="$ps_has_cgroup" '
        function is_ide_candidate(name, lower) {
            lower = tolower(name)
            return lower == "java" || lower == "javaw" || \
                   lower == "goland" || lower == "goland.sh" || \
                   lower == "phpstorm" || lower == "phpstorm.sh" || \
                   lower == "pycharm" || lower == "pycharm.sh" || \
                   lower == "webstorm" || lower == "webstorm.sh" || \
                   lower == "clion" || lower == "clion.sh" || \
                   lower == "datagrip" || lower == "datagrip.sh" || \
                   lower == "rider" || lower == "rider.sh" || \
                   lower == "rustrover" || lower == "rustrover.sh" || \
                   lower == "rubymine" || lower == "rubymine.sh" || \
                   lower == "idea" || lower == "idea.sh" || \
                   lower == "code" || lower == "code-insiders" || lower == "codium" || \
                   lower == "eclipse" || lower == "netbeans" || \
                   lower == "sublime_text" || lower == "zed"
        }
        # Read the same per-process cgroup metadata that procps exposes in its
        # cgroup column, but inside the existing AWK scan. Prefer unified v2,
        # then the v1 systemd controller, then the first available hierarchy.
        function read_process_cgroup(pid, path, file, line, count, fields) {
            file = proc_root "/" pid "/cgroup"
            while ((getline line < file) > 0) {
                count = split(line, fields, ":")
                if (count < 3) continue
                if (fields[1] == "0" && fields[2] == "") {
                    path = fields[3]
                    break
                }
                if (fields[2] == "name=systemd") path = fields[3]
                else if (path == "") path = fields[3]
            }
            close(file)
            cgroup_lookups++
            return path
        }
        BEGIN {
            previous_cs = -1
            while ((getline previous_line < previous_file) > 0) {
                fields_count = split(previous_line, previous_fields, "\t")
                if (previous_fields[1] == "T") previous_cs = previous_fields[2] + 0
                else if (previous_fields[1] == "P" && fields_count >= 4) {
                    previous_start[previous_fields[2]] = previous_fields[3]
                    previous_ticks[previous_fields[2]] = previous_fields[4] + 0
                }
            }
            close(previous_file)
            elapsed_cs = now_cs - previous_cs
            nul = sprintf("%c", 0)
            process_rows = 0
            proc_stat_reads = 0
            cmdline_reads = 0
            cgroup_lookups = 0
        }
        {
            line = $0
            sub(/^[ \t]+/, "", line)

            # Parse PID, PPID and RSS. CPU-mode legacy callers may still include
            # a fourth cgroup field; the lean runtime format leaves the complete
            # comm remainder intact, including names that contain spaces.
            if (!match(line, /^[^ \t]+/)) next
            pid = substr(line, RSTART, RLENGTH); line = substr(line, RLENGTH + 1)
            sub(/^[ \t]+/, "", line)
            if (!match(line, /^[^ \t]+/)) next
            ppid = substr(line, RSTART, RLENGTH); line = substr(line, RLENGTH + 1)
            sub(/^[ \t]+/, "", line)
            if (!match(line, /^[^ \t]+/)) next
            rss = substr(line, RSTART, RLENGTH); line = substr(line, RLENGTH + 1)
            sub(/^[ \t]+/, "", line)
            cgroup = "-"
            if (ps_has_cgroup) {
                if (!match(line, /^[^ \t]+/)) next
                cgroup = substr(line, RSTART, RLENGTH); line = substr(line, RLENGTH + 1)
                sub(/^[ \t]+/, "", line)
            }
            comm = line
            if (ps_has_cgroup && comm == "") { comm = cgroup; cgroup = "-" }

            if (pid !~ /^[0-9]+$/ || comm == "") next
            if (ppid !~ /^[0-9]+$/) ppid = 0
            if (rss !~ /^[0-9]+$/) rss = 0
            if (cgroup == "") cgroup = "-"
            process_rows++

            stat_path = proc_root "/" pid "/stat"
            stat_result = (getline stat_line < stat_path)
            close(stat_path)
            if (stat_result <= 0) next
            proc_stat_reads++

            # comm in /proc/PID/stat may contain spaces and closing parentheses; strip through
            # its final closing parenthesis before reading fields 3 onward.
            stat_rest = stat_line
            sub(/^.*\) /, "", stat_rest)
            stat_fields_count = split(stat_rest, stat_fields, /[ \t]+/)
            if (stat_fields_count < 20 || \
                stat_fields[12] !~ /^[0-9]+$/ || stat_fields[13] !~ /^[0-9]+$/ || \
                stat_fields[20] !~ /^[0-9]+$/) next

            ticks = stat_fields[12] + stat_fields[13]
            start = stat_fields[20]
            if (!ps_has_cgroup) {
                resolved_cgroup = read_process_cgroup(pid)
                if (resolved_cgroup != "") cgroup = resolved_cgroup
            }
            cpu = 0
            if (previous_cs >= 0 && elapsed_cs > 0) {
                if ((pid in previous_start) && previous_start[pid] == start) {
                    delta = ticks - previous_ticks[pid]
                    if (delta >= 0) cpu = delta * 10000 / (clk_tck * elapsed_cs)
                } else if (start ~ /^[0-9]+$/ && clk_tck > 0 && \
                           (start * 100 / clk_tck) >= previous_cs) {
                    # A process born during this interval contributes all
                    # observed CPU ticks to the current sample.
                    cpu = ticks * 10000 / (clk_tck * elapsed_cs)
                }
            }

            cmdline = "-"
            if (is_ide_candidate(comm)) {
                cmdline_reads++
                cmdline_path = proc_root "/" pid "/cmdline"
                if ((getline raw_cmdline < cmdline_path) > 0) {
                    close(cmdline_path)
                    gsub(nul, " ", raw_cmdline)
                    gsub(/[\t\r\n]/, " ", raw_cmdline)
                    sub(/[ ]+$/, "", raw_cmdline)
                    if (raw_cmdline != "") cmdline = raw_cmdline
                } else {
                    close(cmdline_path)
                }
            }

            printf "%s\t%.4f\t%.0f\t%s\t%s\t%s\t%s\n", \
                comm, cpu, rss, pid, ppid, cgroup, cmdline
            printf "P\t%s\t%s\t%.0f\n", pid, start, ticks >> next_state
        }
        END {
            close(next_state)
            if (profile_file != "" && profile_run_id != "") {
                printf "%s\tprocess_rows\t%d\n", profile_run_id, process_rows >> profile_file
                printf "%s\tproc_stat_reads\t%d\n", profile_run_id, proc_stat_reads >> profile_file
                printf "%s\tcmdline_reads\t%d\n", profile_run_id, cmdline_reads >> profile_file
                printf "%s\tcgroup_lookups\t%d\n", profile_run_id, cgroup_lookups >> profile_file
                close(profile_file)
            }
        }
    '
}

# Build the CPU snapshot directly from /proc/<pid>/stat paths. The stat file
# already contains PID, comm, PPID, CPU ticks, starttime and resident pages, so
# asking procps to build a second inventory duplicates information that the
# CPU scanner immediately rereads. Bash expands the PID paths; AWK reads each
# stat file once and resolves cgroup metadata in the same pass.
calculate_process_cpu_snapshot_from_procfs() {
    local previous_file="$1" now_cs="$2" clk_tck="$3" proc_root="$4"
    local next_state="$5" page_size="$6" profile_file="${7:-}" profile_run_id="${8:-}"

    awk -v previous_file="$previous_file" -v now_cs="$now_cs" \
        -v clk_tck="$clk_tck" -v proc_root="$proc_root" \
        -v next_state="$next_state" -v page_size="$page_size" \
        -v profile_file="$profile_file" -v profile_run_id="$profile_run_id" '
        function is_ide_candidate(name, lower) {
            lower = tolower(name)
            return lower == "java" || lower == "javaw" || \
                   lower == "goland" || lower == "goland.sh" || \
                   lower == "phpstorm" || lower == "phpstorm.sh" || \
                   lower == "pycharm" || lower == "pycharm.sh" || \
                   lower == "webstorm" || lower == "webstorm.sh" || \
                   lower == "clion" || lower == "clion.sh" || \
                   lower == "datagrip" || lower == "datagrip.sh" || \
                   lower == "rider" || lower == "rider.sh" || \
                   lower == "rustrover" || lower == "rustrover.sh" || \
                   lower == "rubymine" || lower == "rubymine.sh" || \
                   lower == "idea" || lower == "idea.sh" || \
                   lower == "code" || lower == "code-insiders" || lower == "codium" || \
                   lower == "eclipse" || lower == "netbeans" || \
                   lower == "sublime_text" || lower == "zed"
        }
        function read_process_cgroup(pid, path, file, line, count, fields) {
            file = proc_root "/" pid "/cgroup"
            path = ""
            while ((getline line < file) > 0) {
                count = split(line, fields, ":")
                if (count < 3) continue
                if (fields[1] == "0" && fields[2] == "") {
                    path = fields[3]
                    break
                }
                if (fields[2] == "name=systemd") path = fields[3]
                else if (path == "") path = fields[3]
            }
            close(file)
            cgroup_lookups++
            return path
        }
        BEGIN {
            previous_cs = -1
            while ((getline previous_line < previous_file) > 0) {
                fields_count = split(previous_line, previous_fields, "\t")
                if (previous_fields[1] == "T") previous_cs = previous_fields[2] + 0
                else if (previous_fields[1] == "P" && fields_count >= 4) {
                    previous_start[previous_fields[2]] = previous_fields[3]
                    previous_ticks[previous_fields[2]] = previous_fields[4] + 0
                }
            }
            close(previous_file)
            elapsed_cs = now_cs - previous_cs
            nul = sprintf("%c", 0)
            process_rows = 0
            proc_stat_reads = 0
            cmdline_reads = 0
            cgroup_lookups = 0
        }
        {
            stat_path = $0
            sub(/[\r\n]+$/, "", stat_path)
            if (stat_path == "" || stat_path !~ /\/stat$/) next
            pid_path = stat_path
            sub(/\/stat$/, "", pid_path)
            sub(/^.*\//, "", pid_path)
            pid = pid_path
            if (pid !~ /^[0-9]+$/) next
            process_rows++

            stat_result = (getline stat_line < stat_path)
            close(stat_path)
            if (stat_result <= 0) next
            proc_stat_reads++

            # Linux stat comm is parenthesized and may contain spaces or `)`.
            # Strip through the final `) ` delimiter, then recover comm from
            # the prefix before it without assuming a fixed comm width.
            stat_rest = stat_line
            sub(/^.*\) /, "", stat_rest)
            stat_fields_count = split(stat_rest, stat_fields, /[ \t]+/)
            if (stat_fields_count < 22 || \
                stat_fields[2] !~ /^[0-9]+$/ || \
                stat_fields[12] !~ /^[0-9]+$/ || stat_fields[13] !~ /^[0-9]+$/ || \
                stat_fields[20] !~ /^[0-9]+$/ || stat_fields[22] !~ /^-?[0-9]+$/) next

            prefix_length = length(stat_line) - length(stat_rest) - 2
            if (prefix_length < 1) next
            stat_prefix = substr(stat_line, 1, prefix_length)
            open_paren = index(stat_prefix, "(")
            if (open_paren < 1) next
            comm = substr(stat_prefix, open_paren + 1)
            gsub(/[\t\r\n]/, " ", comm)
            sub(/[ ]+$/, "", comm)
            if (comm == "") next

            ppid = stat_fields[2]
            ticks = stat_fields[12] + stat_fields[13]
            start = stat_fields[20]
            rss_pages = stat_fields[22] + 0
            if (rss_pages < 0) rss_pages = 0
            rss = int(rss_pages * page_size / 1024)
            # Cgroup paths are only used to recover IDE ownership when a
            # process tree is detached/reparented. Defer those per-PID file
            # opens until the complete stat inventory is known: when no IDE
            # candidate exists, cgroup attribution cannot produce a group and
            # reading hundreds of cgroup files is pure overhead.

            cpu = 0
            if (previous_cs >= 0 && elapsed_cs > 0) {
                if ((pid in previous_start) && previous_start[pid] == start) {
                    delta = ticks - previous_ticks[pid]
                    if (delta >= 0) cpu = delta * 10000 / (clk_tck * elapsed_cs)
                } else if (start ~ /^[0-9]+$/ && clk_tck > 0 && \
                           (start * 100 / clk_tck) >= previous_cs) {
                    cpu = ticks * 10000 / (clk_tck * elapsed_cs)
                }
            }

            cmdline = "-"
            if (is_ide_candidate(comm)) {
                cmdline_reads++
                cmdline_path = proc_root "/" pid "/cmdline"
                if ((getline raw_cmdline < cmdline_path) > 0) {
                    close(cmdline_path)
                    gsub(nul, " ", raw_cmdline)
                    gsub(/[\t\r\n]/, " ", raw_cmdline)
                    sub(/[ ]+$/, "", raw_cmdline)
                    if (raw_cmdline != "") cmdline = raw_cmdline
                } else {
                    close(cmdline_path)
                }
            }

            i = ++valid_process_count
            proc_name[i] = comm
            proc_cpu[i] = cpu
            proc_rss[i] = rss
            proc_pid[i] = pid
            proc_ppid[i] = ppid
            proc_start[i] = start
            proc_ticks[i] = ticks
            proc_cmdline[i] = cmdline
            if (is_ide_candidate(comm)) ide_candidate_count++
        }
        END {
            # Preserve the full cgroup fallback whenever at least one potential
            # IDE root is present. In the common no-IDE case, all cgroup fields
            # remain '-' because there can be no cgroup_ide_group to consult.
            for (i = 1; i <= valid_process_count; i++) {
                cgroup = "-"
                if (ide_candidate_count > 0) {
                    resolved_cgroup = read_process_cgroup(proc_pid[i])
                    if (resolved_cgroup != "") cgroup = resolved_cgroup
                }
                printf "%s\t%.4f\t%.0f\t%s\t%s\t%s\t%s\n", \
                    proc_name[i], proc_cpu[i], proc_rss[i], proc_pid[i], \
                    proc_ppid[i], cgroup, proc_cmdline[i]
                printf "P\t%s\t%s\t%.0f\n", \
                    proc_pid[i], proc_start[i], proc_ticks[i] >> next_state
            }
            close(next_state)
            if (profile_file != "" && profile_run_id != "") {
                printf "%s\tprocess_rows\t%d\n", profile_run_id, process_rows >> profile_file
                printf "%s\tproc_stat_reads\t%d\n", profile_run_id, proc_stat_reads >> profile_file
                printf "%s\tcmdline_reads\t%d\n", profile_run_id, cmdline_reads >> profile_file
                printf "%s\tcgroup_lookups\t%d\n", profile_run_id, cgroup_lookups >> profile_file
                close(profile_file)
            }
        }
    '
}

# Build the RAM-only process snapshot from the `ps` inventory in one AWK pass.
# The older path split and printed every process row in a Bash while/read loop;
# on desktops with hundreds of processes that repeated shell parsing becomes a
# measurable part of the RAM collector. Keep the same five-column snapshot API
# as before and do not touch /proc/<pid>/stat in this path.
calculate_process_ram_snapshot_from_ps() {
    local profile_file="${1:-}" profile_run_id="${2:-}"
    # RAM attribution uses only process identity and RSS. Avoid asking procps
    # to resolve each process cgroup (needed only by CPU/IDE attribution), and
    # parse the remaining comm field intact because it may contain spaces.
    awk -v profile_file="$profile_file" -v profile_run_id="$profile_run_id" '
        {
            line = $0
            sub(/^[ \t]+/, "", line)
            if (!match(line, /^[^ \t]+/)) next
            pid = substr(line, RSTART, RLENGTH); line = substr(line, RLENGTH + 1)
            sub(/^[ \t]+/, "", line)
            if (!match(line, /^[^ \t]+/)) next
            ppid = substr(line, RSTART, RLENGTH); line = substr(line, RLENGTH + 1)
            sub(/^[ \t]+/, "", line)
            if (!match(line, /^[^ \t]+/)) next
            rss = substr(line, RSTART, RLENGTH); line = substr(line, RLENGTH + 1)
            sub(/^[ \t]+/, "", line)
            comm = line
            if (pid !~ /^[0-9]+$/ || comm == "") next
            if (ppid !~ /^[0-9]+$/) ppid = 0
            if (rss !~ /^[0-9]+$/) rss = 0
            printf "%s\t0.0000\t%s\t%s\t%s\n", comm, rss, pid, ppid
            process_rows++
        }
        END {
            if (profile_file != "" && profile_run_id != "") {
                printf "%s\tram_process_rows\t%d\n", profile_run_id, process_rows >> profile_file
                close(profile_file)
            }
        }
    '
}

# Calculate process CPU usage over the interval between two System Monitor polls.
# `ps %CPU` is a lifetime average, which badly overstates short-lived commands
# (for example the `ps` process used to collect this snapshot). Read CPU ticks
# from /proc/<pid>/stat and compare with the previous snapshot instead. CPU rows
# may include a sixth metadata field with an IDE JVM command line for attribution.
_get_process_snapshot_unlocked() {
    local want_cpu="${1:-1}"
    local runtime_dir="${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}"
    local snapshot_tmp_prefix="${2:-$runtime_dir/top-apps-snapshot.${BASHPID:-$$}.${RANDOM}${RANDOM}.${RANDOM}}"
    local uid="${UID:-$(id -u)}"
    local state_file="$runtime_dir/quickshell-top-apps-cpu-${uid}.tsv"
    local previous_file="" next_state previous_file_is_temp=0
    local uptime uptime_seconds uptime_fraction now_cs clk_tck page_size previous_page_size ps_output ps_format
    local use_procfs_inventory=1 nullglob_was_enabled=0
    local profile_proc_inventory_start=0 profile_proc_inventory_end=0
    local -a proc_stat_paths=()
    local proc_root="${TOP_APPS_PROC_ROOT:-/proc}"
    local proc_stat_path="${TOP_APPS_PROC_STAT:-/proc/stat}"
    local system_counters previous_system_counters previous_clk_tck current_busy current_total previous_busy previous_total system_load_pct
    local profile_ps_start=0 profile_ps_end=0 profile_scan_awk_start=0 profile_scan_awk_end=0
    local profile_ram_scan_awk_start=0 profile_ram_scan_awk_end=0
    local snapshot_output=''
    local profile_enabled=0
    [[ -n "${TOP_APPS_PROFILE_FILE:-}" && -n "${TOP_APPS_PROFILE_RUN_ID:-}" ]] && profile_enabled=1
    [[ "$want_cpu" == "1" ]] || want_cpu=0

    # State lives in XDG_RUNTIME_DIR and is private to the current user.
    # Tests may point XDG_RUNTIME_DIR to an isolated temporary directory.
    [[ -d "$runtime_dir" && -w "$runtime_dir" ]] || runtime_dir="/tmp"
    state_file="$runtime_dir/quickshell-top-apps-cpu-${uid}.tsv"

    # CPU mode compares the previous PID baseline to the live /proc scan inside
    # one AWK pass. RAM-only mode needs no per-PID stat reads or CPU baseline.
    if [[ "$want_cpu" == "1" ]]; then
        if [[ -r "$state_file" ]]; then
            previous_file="$state_file"
        else
            previous_file="${snapshot_tmp_prefix}.previous"
            _top_apps_create_private_temp_file "$previous_file" || return 1
            previous_file_is_temp=1
            printf 'T\t-1\n' > "$previous_file"
        fi
    fi
    next_state="${snapshot_tmp_prefix}.state"
    _top_apps_create_private_temp_file "$next_state" || {
        if [[ "$previous_file_is_temp" == "1" ]]; then
            if (( profile_enabled )); then _top_apps_profile_exec rm; fi
            rm -f "$previous_file"
        fi
        return 1
    }

    if [[ "$want_cpu" == "1" ]]; then
        if ! IFS=' ' read -r uptime _ < /proc/uptime; then
            if [[ "$previous_file_is_temp" == "1" ]]; then
                if (( profile_enabled )); then _top_apps_profile_exec rm; fi
                rm -f "$previous_file"
            fi
            if (( profile_enabled )); then _top_apps_profile_exec rm; fi
            rm -f "$next_state"
            return 1
        fi
        uptime_seconds="${uptime%%.*}"
        uptime_fraction="${uptime#*.}00"
        uptime_fraction="${uptime_fraction:0:2}"
        [[ "$uptime_seconds" =~ ^[0-9]+$ && "$uptime_fraction" =~ ^[0-9]{2}$ ]] || {
            if [[ "$previous_file_is_temp" == "1" ]]; then
                if (( profile_enabled )); then _top_apps_profile_exec rm; fi
                rm -f "$previous_file"
            fi
            if (( profile_enabled )); then _top_apps_profile_exec rm; fi
            rm -f "$next_state"
            return 1
        }
        now_cs=$((10#$uptime_seconds * 100 + 10#$uptime_fraction))
        # CLK_TCK is invariant for this running Linux system. Reuse it from
        # the previous sample instead of spawning getconf on every poll; old
        # state files without a C record still fall back to getconf once.
        previous_system_counters=''
        previous_clk_tck=''
        previous_page_size=''
        while IFS=$'\t' read -r state_marker state_a state_b _; do
            case "$state_marker" in
                S) previous_system_counters="$state_a $state_b" ;;
                C) previous_clk_tck="$state_a" ;;
                B) previous_page_size="$state_a" ;;
                # State headers are written before the per-process P records.
                # AWK reads those records separately, so stop this Bash pass at
                # the first PID baseline instead of iterating over every process.
                P) break ;;
            esac
        done < "$previous_file"
        if [[ "$previous_clk_tck" =~ ^[1-9][0-9]*$ ]]; then
            clk_tck="$previous_clk_tck"
        else
            if (( profile_enabled )); then _top_apps_profile_exec getconf; fi
            clk_tck="$(getconf CLK_TCK 2>/dev/null || printf '100')"
            [[ "$clk_tck" =~ ^[1-9][0-9]*$ ]] || clk_tck=100
        fi
        # The direct procfs inventory derives RSS from stat field 24 (pages).
        # Cache the kernel page size alongside CLK_TCK so getconf is not part
        # of steady-state polling. Tests and old state files remain compatible.
        page_size="$previous_page_size"
        if [[ "${TOP_APPS_CPU_INVENTORY:-procfs}" == "ps" ]]; then
            use_procfs_inventory=0
        elif [[ ! "$page_size" =~ ^[1-9][0-9]*$ ]]; then
            if (( profile_enabled )); then _top_apps_profile_exec getconf; fi
            page_size="$(getconf PAGESIZE 2>/dev/null || true)"
        fi
        if [[ ! "$page_size" =~ ^[1-9][0-9]*$ || "$page_size" -lt 1024 ]]; then
            use_procfs_inventory=0
            page_size=''
        fi
        printf 'T\t%s\nC\t%s\n' "$now_cs" "$clk_tck" >> "$next_state"
        if (( use_procfs_inventory )) && [[ -n "$page_size" ]]; then
            printf 'B\t%s\n' "$page_size" >> "$next_state"
        fi

        # Sample aggregate /proc/stat counters at the same start-of-poll point
        # as the process CPU baseline, so the residual row reflects the overall
        # busy percentage over this monitor interval.
        system_counters=''
        cpu_read_aggregate_counters_into system_counters "$proc_stat_path" 2>/dev/null || system_counters=''
        if [[ "$system_counters" =~ ^([0-9]+)[[:space:]]+([0-9]+)$ ]]; then
            current_busy="${BASH_REMATCH[1]}"
            current_total="${BASH_REMATCH[2]}"
            printf 'S\t%s\t%s\n' "$current_busy" "$current_total" >> "$next_state"
            # Previous S and C records were read together above using Bash,
            # avoiding both an AWK parse and a second pass over the state file.
            if [[ "$previous_system_counters" =~ ^([0-9]+)[[:space:]]+([0-9]+)$ ]]; then
                previous_busy="${BASH_REMATCH[1]}"
                previous_total="${BASH_REMATCH[2]}"
                calculate_system_load_percent "$previous_busy" "$previous_total" "$current_busy" "$current_total" system_load_pct
                printf 'L\t%s\n' "$system_load_pct" >> "$next_state"
            fi
        fi
    else
        # RAM-only polling needs process names, parent IDs and RSS from `ps`,
        # but no per-PID stat reads or CPU counter/timing work. Clear the saved
        # CPU baseline so re-enabling CPU starts with a fresh sample pair.
        printf 'T\t-1\n' >> "$next_state"
    fi

    snapshot_output=''
    if [[ "$want_cpu" == "1" && "$use_procfs_inventory" == "1" ]]; then
        # Enumerate numeric /proc PID directories with Bash globbing rather than
        # launching ps. AWK receives stat paths as input and reads each file once.
        if shopt -q nullglob; then nullglob_was_enabled=1; fi
        shopt -s nullglob
        if (( profile_enabled )); then _top_apps_profile_clock profile_proc_inventory_start; fi
        proc_stat_paths=( "$proc_root"/[0-9]*/stat )
        if (( profile_enabled )); then _top_apps_profile_clock profile_proc_inventory_end; fi
        if (( nullglob_was_enabled == 0 )); then shopt -u nullglob; fi
        if (( profile_enabled && profile_proc_inventory_end >= profile_proc_inventory_start && profile_proc_inventory_start > 0 )); then
            _top_apps_profile_record proc_inventory_us "$((profile_proc_inventory_end - profile_proc_inventory_start))"
        fi
        if (( ${#proc_stat_paths[@]} > 0 )); then
            if (( profile_enabled )); then _top_apps_profile_clock profile_scan_awk_start; fi
            if (( profile_enabled )); then _top_apps_profile_exec awk; fi
            snapshot_output="$(printf '%s\n' "${proc_stat_paths[@]}" | calculate_process_cpu_snapshot_from_procfs \
                "$previous_file" "$now_cs" "$clk_tck" "$proc_root" "$next_state" "$page_size" \
                "${TOP_APPS_PROFILE_FILE:-}" "${TOP_APPS_PROFILE_RUN_ID:-}")" || {
                    if [[ "$previous_file_is_temp" == "1" ]]; then
                        if (( profile_enabled )); then _top_apps_profile_exec rm; fi
                        rm -f "$previous_file"
                    fi
                    if (( profile_enabled )); then _top_apps_profile_exec rm; fi
                    rm -f "$next_state"
                    return 1
                }
            if (( profile_enabled )); then _top_apps_profile_clock profile_scan_awk_end; fi
            if (( profile_enabled && profile_scan_awk_end >= profile_scan_awk_start && profile_scan_awk_start > 0 )); then
                _top_apps_profile_record proc_scan_awk_us "$((profile_scan_awk_end - profile_scan_awk_start))"
            fi
        fi
    elif [[ "$want_cpu" == "1" ]]; then
        # Compatibility fallback (or explicit A/B mode): keep the v2063 ps
        # inventory path available when page-size discovery is unavailable.
        ps_format='pid,ppid,rss,comm'
        if (( profile_enabled )); then _top_apps_profile_clock profile_ps_start; fi
        if (( profile_enabled )); then _top_apps_profile_exec ps; fi
        ps_output="$(LC_ALL=C ps -ww --no-header -eo "$ps_format" 2>/dev/null)" || {
            if [[ "$previous_file_is_temp" == "1" ]]; then
                if (( profile_enabled )); then _top_apps_profile_exec rm; fi
                rm -f "$previous_file"
            fi
            if (( profile_enabled )); then _top_apps_profile_exec rm; fi
            rm -f "$next_state"
            return 1
        }
        if (( profile_enabled )); then _top_apps_profile_clock profile_ps_end; fi
        if (( profile_enabled && profile_ps_end >= profile_ps_start && profile_ps_start > 0 )); then
            _top_apps_profile_record ps_us "$((profile_ps_end - profile_ps_start))"
        fi
        if (( profile_enabled )); then _top_apps_profile_clock profile_scan_awk_start; fi
        if (( profile_enabled )); then _top_apps_profile_exec awk; fi
        snapshot_output="$(calculate_process_cpu_snapshot_from_ps \
            "$previous_file" "$now_cs" "$clk_tck" "$proc_root" "$next_state" \
            "${TOP_APPS_PROFILE_FILE:-}" "${TOP_APPS_PROFILE_RUN_ID:-}" 0 <<< "$ps_output")" || {
                if [[ "$previous_file_is_temp" == "1" ]]; then
                    if (( profile_enabled )); then _top_apps_profile_exec rm; fi
                    rm -f "$previous_file"
                fi
                if (( profile_enabled )); then _top_apps_profile_exec rm; fi
                rm -f "$next_state"
                return 1
            }
        if (( profile_enabled )); then _top_apps_profile_clock profile_scan_awk_end; fi
        if (( profile_enabled && profile_scan_awk_end >= profile_scan_awk_start && profile_scan_awk_start > 0 )); then
            _top_apps_profile_record proc_scan_awk_us "$((profile_scan_awk_end - profile_scan_awk_start))"
        fi
    else
        # RAM-only needs the compact ps inventory but no per-PID stat/cgroup.
        ps_format='pid,ppid,rss,comm'
        if (( profile_enabled )); then _top_apps_profile_clock profile_ps_start; fi
        if (( profile_enabled )); then _top_apps_profile_exec ps; fi
        ps_output="$(LC_ALL=C ps -ww --no-header -eo "$ps_format" 2>/dev/null)" || {
            if [[ "$previous_file_is_temp" == "1" ]]; then
                if (( profile_enabled )); then _top_apps_profile_exec rm; fi
                rm -f "$previous_file"
            fi
            if (( profile_enabled )); then _top_apps_profile_exec rm; fi
            rm -f "$next_state"
            return 1
        }
        if (( profile_enabled )); then _top_apps_profile_clock profile_ps_end; fi
        if (( profile_enabled && profile_ps_end >= profile_ps_start && profile_ps_start > 0 )); then
            _top_apps_profile_record ps_us "$((profile_ps_end - profile_ps_start))"
        fi
        if (( profile_enabled )); then _top_apps_profile_clock profile_ram_scan_awk_start; fi
        if (( profile_enabled )); then _top_apps_profile_exec awk; fi
        if ! calculate_process_ram_snapshot_from_ps \
            "${TOP_APPS_PROFILE_FILE:-}" "${TOP_APPS_PROFILE_RUN_ID:-}" <<< "$ps_output"; then
            if [[ "$previous_file_is_temp" == "1" ]]; then
                if (( profile_enabled )); then _top_apps_profile_exec rm; fi
                rm -f "$previous_file"
            fi
            if (( profile_enabled )); then _top_apps_profile_exec rm; fi
            rm -f "$next_state"
            return 1
        fi
        if (( profile_enabled )); then _top_apps_profile_clock profile_ram_scan_awk_end; fi
        if (( profile_enabled && profile_ram_scan_awk_end >= profile_ram_scan_awk_start && profile_ram_scan_awk_start > 0 )); then
            _top_apps_profile_record ram_proc_scan_awk_us "$((profile_ram_scan_awk_end - profile_ram_scan_awk_start))"
        fi
    fi
    [[ -z "$snapshot_output" ]] || printf '%s\n' "$snapshot_output"

    # Replace the prior sample only after collecting a complete new snapshot.
    if {
        [[ "$want_cpu" == "1" && -n "$snapshot_output" ]] ||
        [[ "$want_cpu" != "1" ]]
    }; then
        if (( profile_enabled )); then _top_apps_profile_exec mv; fi
        mv -f -- "$next_state" "$state_file"
    fi
    if [[ "$previous_file_is_temp" == "1" ]]; then
        if (( profile_enabled )); then _top_apps_profile_exec rm; fi
        rm -f "$previous_file"
    fi
    # A successful atomic rename already consumed next_state. Avoid launching
    # rm -f for that now-nonexistent path on every normal poll; retain cleanup
    # when the snapshot was empty or the rename did not move the file.
    if [[ -e "$next_state" ]]; then
        if (( profile_enabled )); then _top_apps_profile_exec rm; fi
        rm -f "$next_state"
    fi
}

get_process_snapshot() {
    local want_cpu="${1:-1}"
    [[ "$want_cpu" == "1" ]] || want_cpu=0
    local runtime_dir="${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}"
    local uid="${UID:-$(id -u)}"
    local state_file
    [[ -d "$runtime_dir" && -w "$runtime_dir" ]] || runtime_dir="/tmp"
    state_file="$runtime_dir/quickshell-top-apps-cpu-${uid}.tsv"

    # Give each poll unique state-file paths. The EXIT trap removes partial
    # files if Quickshell cancels the owning Process during lock wait or scan.
    (
        local snapshot_tmp_prefix=''
        _top_apps_cleanup_snapshot_workspace() {
            local status=$? temp_path
            trap - EXIT
            if [[ -n "$snapshot_tmp_prefix" ]]; then
                for temp_path in "${snapshot_tmp_prefix}.previous" "${snapshot_tmp_prefix}.state"; do
                    if [[ -e "$temp_path" || -L "$temp_path" ]]; then
                        rm -f -- "$temp_path" 2>/dev/null || true
                    fi
                done
            fi
            exit "$status"
        }
        trap '_top_apps_cleanup_snapshot_workspace' EXIT
        trap 'exit 129' HUP
        trap 'exit 130' INT
        trap 'exit 143' TERM

        umask 077
        # BASHPID distinguishes concurrent poll subshells; RANDOM adds stale
        # crash leftovers/process-ID reuse protection. Files are created later,
        # after flock succeeds, with noclobber/O_EXCL semantics.
        snapshot_tmp_prefix="$runtime_dir/top-apps-snapshot.${BASHPID:-$$}.${RANDOM}${RANDOM}.${RANDOM}"

        # Keep interval sampling single-writer: two overlapping polls must not
        # compare against the same previous sample and double-count the interval.
        if command -v flock >/dev/null 2>&1; then
            # The restrictive umask keeps the persistent per-user lock private
            # without spawning chmod on every CPU/RAM snapshot.
            exec 9>>"${state_file}.lock" || exit 1
            if _top_apps_profile_enabled; then _top_apps_profile_exec flock; fi
            flock -x 9 || exit 1
        fi
        _get_process_snapshot_unlocked "$want_cpu" "$snapshot_tmp_prefix"
    )
}

# Aggregate rows by application group. Most programs are grouped by comm as
# before. Firefox-family browsers also spawn processes named "Isolated Web Co"
# (the Linux comm name is truncated); those descendants are assigned to the
# nearest Zen/Firefox-family ancestor in the process tree.
# Input TSV: comm, CPU %, RSS KiB, PID, PPID.
# Output TSV: group name, aggregated metric, member count, representative PID.
aggregate_process_rows() {
    local metric="${1:-cpu}"
    local row_limit="${2:-5}"
    local format_capacity="${3:-}"
    local cpu_remainder_load="${4:-}"
    local cpu_remainder_label="${5:-Система/прочее}"
    [[ "$metric" == "mem" ]] || metric="cpu"
    [[ "$row_limit" =~ ^[0-9]+$ ]] || row_limit=5
    cpu_remainder_label="${cpu_remainder_label//$'\t'/ }"
    cpu_remainder_label="${cpu_remainder_label//$'\r'/ }"
    cpu_remainder_label="${cpu_remainder_label//$'\n'/ }"
    cpu_remainder_label="${cpu_remainder_label:0:64}"
    cpu_remainder_label="${cpu_remainder_label#"${cpu_remainder_label%%[![:space:]]*}"}"
    cpu_remainder_label="${cpu_remainder_label%"${cpu_remainder_label##*[![:space:]]}"}"
    [[ -n "$cpu_remainder_label" ]] || cpu_remainder_label='Система/прочее'

    # Keep sorting and limiting in the same AWK process. The previous version
    # launched an external `sort` plus a shell pipeline stage on every CPU/RAM
    # refresh. The comparator mirrors `sort -t TAB -k2,2nr`: numeric value
    # descending, with the full output row as an ascending C-locale tie-breaker.
    if _top_apps_profile_enabled; then _top_apps_profile_exec awk; fi
    LC_ALL=C awk -F '\t' -v metric="$metric" -v row_limit="$row_limit" \
        -v format_capacity="$format_capacity" -v cpu_remainder_load="$cpu_remainder_load" \
        -v cpu_remainder_label="$cpu_remainder_label" '
        function is_browser_root(name) {
            return name == "zen" || name == "zen-bin" || \
                   name == "firefox" || name == "firefox-bin" || name == "firefox-esr" || \
                   name == "librewolf" || name == "librewolf-bin" || \
                   name == "floorp" || name == "waterfox"
        }
        function canonical_browser(name) {
            if (name == "zen" || name == "zen-bin") return "zen"
            if (name == "firefox" || name == "firefox-bin" || name == "firefox-esr") return "firefox"
            if (name == "librewolf" || name == "librewolf-bin") return "librewolf"
            return name
        }
        function ide_root_group(name, cmd, lower, lower_cmd) {
            lower = tolower(name)
            lower_cmd = tolower(cmd)

            # Native process names used by several common IDEs/editors.
            if (lower == "goland" || lower == "goland.sh") return "goland"
            if (lower == "phpstorm" || lower == "phpstorm.sh") return "phpstorm"
            if (lower == "pycharm" || lower == "pycharm.sh") return "pycharm"
            if (lower == "webstorm" || lower == "webstorm.sh") return "webstorm"
            if (lower == "clion" || lower == "clion.sh") return "clion"
            if (lower == "datagrip" || lower == "datagrip.sh") return "datagrip"
            if (lower == "rider" || lower == "rider.sh") return "rider"
            if (lower == "rustrover" || lower == "rustrover.sh") return "rustrover"
            if (lower == "rubymine" || lower == "rubymine.sh") return "rubymine"
            if (lower == "idea" || lower == "idea.sh") return "idea"
            if (lower == "code" || lower == "code-insiders" || lower == "codium") return "vscode"
            if (lower == "eclipse") return "eclipse"
            if (lower == "netbeans") return "netbeans"
            if (lower == "sublime_text") return "sublime_text"
            if (lower == "zed") return "zed"

            # JetBrains Linux launchers usually run as `java`; identify the
            # actual product from its JVM selector/prefix, not from the word
            # `java` alone. This covers GoLand, PhpStorm and the other IDEs.
            if (lower_cmd ~ /-didea[.]paths[.]selector=goland/ || lower_cmd ~ /-didea[.]platform[.]prefix=goland/) return "goland"
            if (lower_cmd ~ /-didea[.]paths[.]selector=phpstorm/ || lower_cmd ~ /-didea[.]platform[.]prefix=phpstorm/) return "phpstorm"
            if (lower_cmd ~ /-didea[.]paths[.]selector=pycharm/ || lower_cmd ~ /-didea[.]platform[.]prefix=pycharm/) return "pycharm"
            if (lower_cmd ~ /-didea[.]paths[.]selector=webstorm/ || lower_cmd ~ /-didea[.]platform[.]prefix=webstorm/) return "webstorm"
            if (lower_cmd ~ /-didea[.]paths[.]selector=clion/ || lower_cmd ~ /-didea[.]platform[.]prefix=clion/) return "clion"
            if (lower_cmd ~ /-didea[.]paths[.]selector=datagrip/ || lower_cmd ~ /-didea[.]platform[.]prefix=datagrip/) return "datagrip"
            if (lower_cmd ~ /-didea[.]paths[.]selector=rider/ || lower_cmd ~ /-didea[.]platform[.]prefix=rider/) return "rider"
            if (lower_cmd ~ /-didea[.]paths[.]selector=rustrover/ || lower_cmd ~ /-didea[.]platform[.]prefix=rustrover/) return "rustrover"
            if (lower_cmd ~ /-didea[.]paths[.]selector=rubymine/ || lower_cmd ~ /-didea[.]platform[.]prefix=rubymine/) return "rubymine"
            if (lower_cmd ~ /-didea[.]paths[.]selector=(intellijidea|ideaic|ideaiu)/ || lower_cmd ~ /-didea[.]platform[.]prefix=(idea|intellijidea)/) return "idea"

            if ((lower_cmd ~ /com[.]intellij[.]idea[.]main/ || lower_cmd ~ /com[.]intellij[.]platform[.]ide[.]bootstrap/) && lower_cmd ~ /-didea[.]paths[.]selector=/) return "jetbrains-ide"
            return ""
        }
        function ide_ancestor_group(parent, depth, next_parent) {
            for (depth = 0; depth < 48 && parent != "" && parent > 1; depth++) {
                if (pid_ide_group[parent] != "") return pid_ide_group[parent]
                next_parent = pid_parent[parent]
                if (next_parent == "" || next_parent == parent) break
                parent = next_parent
            }
            return ""
        }
        function row_before(left_value, left_row, right_value, right_row) {
            left_value += 0
            right_value += 0
            if (left_value > right_value) return 1
            if (left_value < right_value) return 0
            return left_row < right_row
        }
        function quicksort(left, right,    i, j, middle, pivot_value, pivot_row, tmp_value, tmp_row) {
            if (left >= right) return
            i = left
            j = right
            middle = int((left + right) / 2)
            pivot_value = out_value[middle]
            pivot_row = out_row[middle]
            while (i <= j) {
                while (i <= right && row_before(out_value[i], out_row[i], pivot_value, pivot_row)) i++
                while (j >= left && row_before(pivot_value, pivot_row, out_value[j], out_row[j])) j--
                if (i <= j) {
                    tmp_value = out_value[i]
                    out_value[i] = out_value[j]
                    out_value[j] = tmp_value
                    tmp_row = out_row[i]
                    out_row[i] = out_row[j]
                    out_row[j] = tmp_row
                    i++
                    j--
                }
            }
            if (left < j) quicksort(left, j)
            if (i < right) quicksort(i, right)
        }
        NF >= 5 {
            i = ++row_count
            proc_name[i] = $1
            proc_cpu[i] = $2 + 0
            proc_rss[i] = $3 + 0
            proc_pid[i] = $4
            proc_ppid[i] = $5
            # New CPU snapshots carry both cgroup and commandline fields. Keep
            # legacy six-column fixtures compatible (their sixth field was cmdline).
            if (NF >= 7) {
                proc_cgroup[i] = $6
                proc_cmdline[i] = ($7 == "-" ? "" : $7)
            } else {
                proc_cgroup[i] = "-"
                proc_cmdline[i] = (NF >= 6 ? $6 : "")
            }
            pid_name[proc_pid[i]] = proc_name[i]
            pid_parent[proc_pid[i]] = proc_ppid[i]
            # IDE/cgroup attribution is a CPU-only feature. RAM aggregation
            # groups by the established browser/process rules and should not
            # spend a per-process lowercasing/selector scan on unused metadata.
            if (metric == "cpu") {
                root_group = ide_root_group(proc_name[i], proc_cmdline[i])
                pid_ide_group[proc_pid[i]] = root_group
                cgroup = proc_cgroup[i]
                if (root_group != "" && cgroup != "" && cgroup != "-") {
                    if (cgroup_ambiguous[cgroup]) {
                        # A single cgroup with roots from different products is
                        # not safe to use as an attribution boundary.
                        cgroup_ide_group[cgroup] = ""
                    } else if (!(cgroup in cgroup_ide_group)) {
                        cgroup_ide_group[cgroup] = root_group
                    } else if (cgroup_ide_group[cgroup] != root_group) {
                        cgroup_ide_group[cgroup] = ""
                        cgroup_ambiguous[cgroup] = 1
                    }
                }
            }
        }
        END {
            # Make cgroup-derived IDE ownership available to descendants that
            # may lack readable cgroup metadata or have an incomplete PPID chain.
            for (i = 1; i <= row_count; i++) {
                cgroup = proc_cgroup[i]
                if (pid_ide_group[proc_pid[i]] == "" && cgroup != "" && cgroup != "-" && \
                    !cgroup_ambiguous[cgroup]) {
                    pid_ide_group[proc_pid[i]] = cgroup_ide_group[cgroup]
                }
            }
            for (i = 1; i <= row_count; i++) {
                name = proc_name[i]
                group = name

                # Browser helper process name is truncated by Linux comm(2).
                # Resolve its owner first so a browser launched from an IDE is
                # still shown as a browser rather than folded into the IDE.
                ide_group = ""
                if (metric == "cpu") {
                    ide_group = pid_ide_group[proc_pid[i]]
                    if (ide_group == "") ide_group = ide_ancestor_group(proc_ppid[i])
                    # If a helper daemon reparented to PID 1, the PPID chain may
                    # no longer reveal its owner. A unique JetBrains/editor
                    # systemd cgroup is the next-best boundary; never attribute
                    # from a cgroup containing multiple IDE roots.
                    cgroup = proc_cgroup[i]
                    if (ide_group == "" && cgroup != "" && cgroup != "-" && !cgroup_ambiguous[cgroup])
                        ide_group = cgroup_ide_group[cgroup]
                }
                if (name ~ /^Isolated Web Co/) {
                    parent = proc_ppid[i]
                    for (depth = 0; depth < 32 && parent != "" && parent > 1; depth++) {
                        parent_name = pid_name[parent]
                        if (is_browser_root(parent_name)) {
                            group = canonical_browser(parent_name)
                            break
                        }
                        next_parent = pid_parent[parent]
                        if (next_parent == "" || next_parent == parent) break
                        parent = next_parent
                    }
                    if (group == name && ide_group != "") group = ide_group
                } else if (is_browser_root(name)) {
                    group = canonical_browser(name)
                } else if (ide_group != "") {
                    # Fold live helper/build descendants into the IDE that
                    # owns their process tree. This generalizes beyond GoLand
                    # to PhpStorm and other JetBrains IDEs (plus common editors).
                    group = ide_group
                }

                cpu = proc_cpu[i]
                rss = proc_rss[i]
                pid = proc_pid[i]
                if (!(group in seen)) {
                    seen[group] = 1
                    order[++group_count] = group
                    count[group] = 0
                }
                cpu_total[group] += cpu
                rss_total[group] += rss
                count[group]++

                if (count[group] == 1 || cpu > best_cpu[group]) {
                    best_cpu[group] = cpu
                    cpu_pid[group] = pid
                }
                if (count[group] == 1 || rss > best_rss[group]) {
                    best_rss[group] = rss
                    mem_pid[group] = pid
                }
            }

            for (j = 1; j <= group_count; j++) {
                group = order[j]
                if (metric == "mem") {
                    value = rss_total[group]
                    pid = mem_pid[group]
                } else {
                    value = cpu_total[group]
                    pid = cpu_pid[group]
                    # Zero-use rows are not useful in a CPU ranking and can
                    # otherwise let transient sampling helpers fill the list.
                    if (value <= 0) continue
                }
                formatted_value = sprintf("%.4f", value)
                out_count++
                out_value[out_count] = formatted_value + 0
                out_row[out_count] = sprintf("%s\t%s\t%d\t%s", group, formatted_value, count[group], pid)
            }

            if (out_count > 1) quicksort(1, out_count)
            for (j = 1; j <= out_count; j++) {
                if (row_limit > 0 && j > row_limit) break
                if (format_capacity != "") {
                    # RAM and CPU hot paths format their already-ranked rows
                    # here, avoiding a second AWK process and TSV round-trip.
                    split(out_row[j], fields, "\t")
                    value = fields[2] + 0
                    ratio = (format_capacity > 0 && value > 0) ? value / format_capacity : 0
                    if (ratio < 0) ratio = 0
                    if (ratio > 1) ratio = 1
                    if (metric == "mem") {
                        if (value >= 1048576) label = sprintf("%.1f Gb", value / 1048576)
                        else if (value >= 1024) label = sprintf("%.1f Mb", value / 1024)
                        else label = sprintf("%.0f Kb", value)
                    } else {
                        label = sprintf("%.1f%%", ratio * 100)
                        cpu_visible_used += value
                    }
                    printf "%s\t%s\t%s\t%s\t%.4f\n", fields[1], label, fields[4], fields[3], ratio
                } else {
                    print out_row[j]
                }
            }

            # The CPU hot path can append the residual row in this same AWK
            # process. Only the visible top groups are subtracted, matching
            # the previous aggregate -> remainder -> format composition.
            if (metric == "cpu" && format_capacity != "" && cpu_remainder_load != "") {
                pct = cpu_remainder_load + 0
                if (pct < 0) pct = 0
                if (pct > 100) pct = 100
                rest = pct * format_capacity / 100 - cpu_visible_used
                if (rest < 0.05) rest = 0
                if (rest > 0) {
                    ratio = (format_capacity > 0) ? rest / format_capacity : 0
                    if (ratio < 0) ratio = 0
                    if (ratio > 1) ratio = 1
                    label = sprintf("%.1f%%", ratio * 100)
                    printf "%s\t%s\t0\t1\t%.4f\n", cpu_remainder_label, label, ratio
                }
            }
        }
    '
}

# Aggregate the CPU and RAM views from one process snapshot in a single AWK
# invocation. CPU and RAM retain their intentionally different IDE grouping
# rules, but share input parsing, parent maps and the process inventory. The
# eighth argument enables an opt-in lazy/cached IDE-cgroup resolution experiment;
# ninth argument emits the final combined JSON directly from this AWK pass;
# arguments ten through twelve optionally add per-section readiness metadata.
aggregate_process_payload_rows() {
    local cpu_row_limit="${1:-4}" cpu_capacity="${2:-0}"
    local cpu_remainder_load="${3:-}" cpu_remainder_label="${4:-Система/прочее}"
    local total_memory_kib="${5:-0}" reuse_maps="${6:-0}" single_pass="${7:-0}" lazy_ide_cgroup="${8:-0}" direct_json="${9:-0}"
    local cpu_ready="${10:-0}" mem_ready="${11:-0}" include_ready="${12:-0}"
    [[ "$reuse_maps" == "1" ]] || reuse_maps=0
    [[ "$single_pass" == "1" ]] || single_pass=0
    [[ "$lazy_ide_cgroup" == "1" ]] || lazy_ide_cgroup=0
    [[ "$direct_json" == "1" && "$single_pass" == "1" ]] || direct_json=0
    [[ "$cpu_row_limit" =~ ^[0-9]+$ ]] || cpu_row_limit=4
    cpu_remainder_label="${cpu_remainder_label//$'\t'/ }"
    cpu_remainder_label="${cpu_remainder_label//$'\r'/ }"
    cpu_remainder_label="${cpu_remainder_label//$'\n'/ }"
    cpu_remainder_label="${cpu_remainder_label:0:64}"
    cpu_remainder_label="${cpu_remainder_label#"${cpu_remainder_label%%[![:space:]]*}"}"
    cpu_remainder_label="${cpu_remainder_label%"${cpu_remainder_label##*[![:space:]]}"}"
    [[ -n "$cpu_remainder_label" ]] || cpu_remainder_label='Система/прочее'
    if _top_apps_profile_enabled; then _top_apps_profile_exec awk; fi
    LC_ALL=C awk -F '\t' -v cpu_row_limit="$cpu_row_limit" \
        -v cpu_capacity="$cpu_capacity" -v cpu_remainder_load="$cpu_remainder_load" \
        -v cpu_remainder_label="$cpu_remainder_label" -v total_memory_kib="$total_memory_kib" \
        -v reuse_maps="$reuse_maps" -v single_pass="$single_pass" -v lazy_ide_cgroup="$lazy_ide_cgroup" \
        -v direct_json="$direct_json" -v cpu_ready="$cpu_ready" \
        -v mem_ready="$mem_ready" -v include_ready="$include_ready" '
        function is_browser_root(name) {
            return name == "zen" || name == "zen-bin" || \
                   name == "firefox" || name == "firefox-bin" || name == "firefox-esr" || \
                   name == "librewolf" || name == "librewolf-bin" || \
                   name == "floorp" || name == "waterfox"
        }
        function canonical_browser(name) {
            if (name == "zen" || name == "zen-bin") return "zen"
            if (name == "firefox" || name == "firefox-bin" || name == "firefox-esr") return "firefox"
            if (name == "librewolf" || name == "librewolf-bin") return "librewolf"
            return name
        }
        function ide_root_group(name, cmd, lower, lower_cmd) {
            lower = tolower(name)
            lower_cmd = tolower(cmd)
            if (lower == "goland" || lower == "goland.sh") return "goland"
            if (lower == "phpstorm" || lower == "phpstorm.sh") return "phpstorm"
            if (lower == "pycharm" || lower == "pycharm.sh") return "pycharm"
            if (lower == "webstorm" || lower == "webstorm.sh") return "webstorm"
            if (lower == "clion" || lower == "clion.sh") return "clion"
            if (lower == "datagrip" || lower == "datagrip.sh") return "datagrip"
            if (lower == "rider" || lower == "rider.sh") return "rider"
            if (lower == "rustrover" || lower == "rustrover.sh") return "rustrover"
            if (lower == "rubymine" || lower == "rubymine.sh") return "rubymine"
            if (lower == "idea" || lower == "idea.sh") return "idea"
            if (lower == "code" || lower == "code-insiders" || lower == "codium") return "vscode"
            if (lower == "eclipse") return "eclipse"
            if (lower == "netbeans") return "netbeans"
            if (lower == "sublime_text") return "sublime_text"
            if (lower == "zed") return "zed"
            if (lower_cmd ~ /-didea[.]paths[.]selector=goland/ || lower_cmd ~ /-didea[.]platform[.]prefix=goland/) return "goland"
            if (lower_cmd ~ /-didea[.]paths[.]selector=phpstorm/ || lower_cmd ~ /-didea[.]platform[.]prefix=phpstorm/) return "phpstorm"
            if (lower_cmd ~ /-didea[.]paths[.]selector=pycharm/ || lower_cmd ~ /-didea[.]platform[.]prefix=pycharm/) return "pycharm"
            if (lower_cmd ~ /-didea[.]paths[.]selector=webstorm/ || lower_cmd ~ /-didea[.]platform[.]prefix=webstorm/) return "webstorm"
            if (lower_cmd ~ /-didea[.]paths[.]selector=clion/ || lower_cmd ~ /-didea[.]platform[.]prefix=clion/) return "clion"
            if (lower_cmd ~ /-didea[.]paths[.]selector=datagrip/ || lower_cmd ~ /-didea[.]platform[.]prefix=datagrip/) return "datagrip"
            if (lower_cmd ~ /-didea[.]paths[.]selector=rider/ || lower_cmd ~ /-didea[.]platform[.]prefix=rider/) return "rider"
            if (lower_cmd ~ /-didea[.]paths[.]selector=rustrover/ || lower_cmd ~ /-didea[.]platform[.]prefix=rustrover/) return "rustrover"
            if (lower_cmd ~ /-didea[.]paths[.]selector=rubymine/ || lower_cmd ~ /-didea[.]platform[.]prefix=rubymine/) return "rubymine"
            if (lower_cmd ~ /-didea[.]paths[.]selector=(intellijidea|ideaic|ideaiu)/ || lower_cmd ~ /-didea[.]platform[.]prefix=(idea|intellijidea)/) return "idea"
            if ((lower_cmd ~ /com[.]intellij[.]idea[.]main/ || lower_cmd ~ /com[.]intellij[.]platform[.]ide[.]bootstrap/) && lower_cmd ~ /-didea[.]paths[.]selector=/) return "jetbrains-ide"
            return ""
        }
        function ide_ancestor_group(parent, depth, next_parent) {
            for (depth = 0; depth < 48 && parent != "" && parent > 1; depth++) {
                if (pid_ide_group[parent] != "") return pid_ide_group[parent]
                next_parent = pid_parent[parent]
                if (next_parent == "" || next_parent == parent) break
                parent = next_parent
            }
            return ""
        }
        # Resolve IDE ownership on demand rather than materializing cgroup-
        # inherited ownership for every PID in a separate full-row pass.
        # Cache both positive and negative results so shared ancestry is not
        # repeatedly walked or rechecked against the cgroup map.
        function resolve_pid_ide_group(pid, cgroup, owner) {
            if (pid in pid_ide_resolved) return pid_ide_resolved[pid]
            owner = pid_ide_group[pid]
            if (owner == "") {
                cgroup = pid_cgroup[pid]
                if (cgroup != "" && cgroup != "-" && !cgroup_ambiguous[cgroup])
                    owner = cgroup_ide_group[cgroup]
            }
            pid_ide_resolved[pid] = owner
            return owner
        }
        function ide_ancestor_group_lazy(parent, depth, next_parent, owner) {
            for (depth = 0; depth < 48 && parent != "" && parent > 1; depth++) {
                owner = resolve_pid_ide_group(parent)
                if (owner != "") return owner
                next_parent = pid_parent[parent]
                if (next_parent == "" || next_parent == parent) break
                parent = next_parent
            }
            return ""
        }
        function row_before(left_value, left_row, right_value, right_row) {
            left_value += 0
            right_value += 0
            if (left_value > right_value) return 1
            if (left_value < right_value) return 0
            return left_row < right_row
        }
        function quicksort(left, right,    i, j, middle, pivot_value, pivot_row, tmp_value, tmp_row) {
            if (left >= right) return
            i = left
            j = right
            middle = int((left + right) / 2)
            pivot_value = out_value[middle]
            pivot_row = out_row[middle]
            while (i <= j) {
                while (i <= right && row_before(out_value[i], out_row[i], pivot_value, pivot_row)) i++
                while (j >= left && row_before(pivot_value, pivot_row, out_value[j], out_row[j])) j--
                if (i <= j) {
                    tmp_value = out_value[i]
                    out_value[i] = out_value[j]
                    out_value[j] = tmp_value
                    tmp_row = out_row[i]
                    out_row[i] = out_row[j]
                    out_row[j] = tmp_row
                    i++
                    j--
                }
            }
            if (left < j) quicksort(left, j)
            if (i < right) quicksort(i, right)
        }
        function clear_array(array, key) {
            for (key in array) delete array[key]
        }
        function aggregate_metric(metric, row_limit, capacity, remainder_load, remainder_label, prefix,
                                  i, j, name, group, parent, ide_group, root_group, cgroup,
                                  next_parent, depth, value, pid, formatted_value, ratio, label,
                                  output, fields, pct, rest) {
            if (metric == "cpu" || !reuse_maps) {
                clear_array(pid_name); clear_array(pid_parent); clear_array(pid_ide_group)
                clear_array(cgroup_ide_group); clear_array(cgroup_ambiguous)
            }
            clear_array(seen); clear_array(order); clear_array(count)
            clear_array(cpu_total); clear_array(rss_total); clear_array(best_cpu); clear_array(best_rss)
            clear_array(cpu_pid); clear_array(mem_pid); clear_array(out_value); clear_array(out_row)
            group_count = 0
            out_count = 0
            cpu_visible_used = 0

            # CPU builds the shared PID/PPID and IDE ownership maps first.
            # The following RAM aggregation can reuse those maps solely for
            # browser-helper parent resolution instead of rebuilding them.
            if (metric == "cpu" || !reuse_maps) {
                for (i = 1; i <= row_count; i++) {
                    pid_name[proc_pid[i]] = proc_name[i]
                    pid_parent[proc_pid[i]] = proc_ppid[i]
                    if (metric == "cpu") {
                        root_group = ide_root_group(proc_name[i], proc_cmdline[i])
                        pid_ide_group[proc_pid[i]] = root_group
                        cgroup = proc_cgroup[i]
                        if (root_group != "" && cgroup != "" && cgroup != "-") {
                            if (cgroup_ambiguous[cgroup]) {
                                cgroup_ide_group[cgroup] = ""
                            } else if (!(cgroup in cgroup_ide_group)) {
                                cgroup_ide_group[cgroup] = root_group
                            } else if (cgroup_ide_group[cgroup] != root_group) {
                                cgroup_ide_group[cgroup] = ""
                                cgroup_ambiguous[cgroup] = 1
                            }
                        }
                    }
                }
            }
            if (metric == "cpu") {
                for (i = 1; i <= row_count; i++) {
                    cgroup = proc_cgroup[i]
                    if (pid_ide_group[proc_pid[i]] == "" && cgroup != "" && cgroup != "-" && !cgroup_ambiguous[cgroup])
                        pid_ide_group[proc_pid[i]] = cgroup_ide_group[cgroup]
                }
            }

            for (i = 1; i <= row_count; i++) {
                name = proc_name[i]
                group = name
                ide_group = ""
                if (metric == "cpu") {
                    ide_group = pid_ide_group[proc_pid[i]]
                    if (ide_group == "") ide_group = ide_ancestor_group(proc_ppid[i])
                    cgroup = proc_cgroup[i]
                    if (ide_group == "" && cgroup != "" && cgroup != "-" && !cgroup_ambiguous[cgroup])
                        ide_group = cgroup_ide_group[cgroup]
                }
                if (name ~ /^Isolated Web Co/) {
                    parent = proc_ppid[i]
                    for (depth = 0; depth < 32 && parent != "" && parent > 1; depth++) {
                        parent_name = pid_name[parent]
                        if (is_browser_root(parent_name)) {
                            group = canonical_browser(parent_name)
                            break
                        }
                        next_parent = pid_parent[parent]
                        if (next_parent == "" || next_parent == parent) break
                        parent = next_parent
                    }
                    if (group == name && ide_group != "") group = ide_group
                } else if (is_browser_root(name)) {
                    group = canonical_browser(name)
                } else if (metric == "cpu" && ide_group != "") {
                    group = ide_group
                }

                if (!(group in seen)) {
                    seen[group] = 1
                    order[++group_count] = group
                    count[group] = 0
                }
                cpu_total[group] += proc_cpu[i]
                rss_total[group] += proc_rss[i]
                count[group]++
                if (count[group] == 1 || proc_cpu[i] > best_cpu[group]) {
                    best_cpu[group] = proc_cpu[i]
                    cpu_pid[group] = proc_pid[i]
                }
                if (count[group] == 1 || proc_rss[i] > best_rss[group]) {
                    best_rss[group] = proc_rss[i]
                    mem_pid[group] = proc_pid[i]
                }
            }

            for (j = 1; j <= group_count; j++) {
                group = order[j]
                if (metric == "mem") {
                    value = rss_total[group]
                    pid = mem_pid[group]
                } else {
                    value = cpu_total[group]
                    pid = cpu_pid[group]
                    if (value <= 0) continue
                }
                formatted_value = sprintf("%.4f", value)
                out_count++
                out_value[out_count] = formatted_value + 0
                out_row[out_count] = sprintf("%s\t%s\t%d\t%s", group, formatted_value, count[group], pid)
            }
            if (out_count > 1) quicksort(1, out_count)
            output = ""
            for (j = 1; j <= out_count; j++) {
                if (row_limit > 0 && j > row_limit) break
                split(out_row[j], fields, "\t")
                value = fields[2] + 0
                ratio = (capacity > 0 && value > 0) ? value / capacity : 0
                if (ratio < 0) ratio = 0
                if (ratio > 1) ratio = 1
                if (metric == "mem") {
                    if (value >= 1048576) label = sprintf("%.1f Gb", value / 1048576)
                    else if (value >= 1024) label = sprintf("%.1f Mb", value / 1024)
                    else label = sprintf("%.0f Kb", value)
                } else {
                    label = sprintf("%.1f%%", ratio * 100)
                    cpu_visible_used += value
                }
                output = output prefix "\t" fields[1] "\t" label "\t" fields[4] "\t" fields[3] "\t" sprintf("%.4f", ratio) "\n"
            }
            if (metric == "cpu" && remainder_load != "") {
                pct = remainder_load + 0
                if (pct < 0) pct = 0
                if (pct > 100) pct = 100
                rest = pct * capacity / 100 - cpu_visible_used
                if (rest < 0.05) rest = 0
                if (rest > 0) {
                    ratio = (capacity > 0) ? rest / capacity : 0
                    if (ratio < 0) ratio = 0
                    if (ratio > 1) ratio = 1
                    label = sprintf("%.1f%%", ratio * 100)
                    output = output prefix "\t" remainder_label "\t" label "\t0\t1\t" sprintf("%.4f", ratio) "\n"
                }
            }
            return output
        }
        # Direct JSON encoder for the combined CPU/RAM result. Names are
        # escaped bytewise; UTF-8 bytes pass through unchanged, while JSON
        # control bytes are encoded. Numeric fields are emitted as numbers.
        function json_quote(value, result, i, c) {
            result = "\""
            for (i = 1; i <= length(value); i++) {
                c = substr(value, i, 1)
                if (c == "\\") result = result "\\\\"
                else if (c == "\"") result = result "\\\""
                else if (c in control_escape) result = result control_escape[c]
                else result = result c
            }
            return result "\""
        }
        function json_number(value) {
            # Aggregation already formats every ratio to exactly four decimal
            # places; preserve that lexical representation to match jq output.
            return sprintf("%.4f", value + 0)
        }
        function encode_combined_json(rows, cpu_ready, mem_ready, include_ready,    n, i, fields_count, fields, row, cpu_json, mem_json, separator, suffix) {
            cpu_json = "["
            mem_json = "["
            separator["C"] = ""
            separator["M"] = ""
            n = split(rows, json_rows, "\n")
            for (i = 1; i <= n; i++) {
                row = json_rows[i]
                if (row == "") continue
                delete fields
                fields_count = split(row, fields, "\t")
                if (fields_count < 6) continue
                if (fields[1] == "C") {
                    cpu_json = cpu_json separator["C"] "{\"name\":" json_quote(fields[2]) \
                        ",\"value\":" json_quote(fields[3]) \
                        ",\"pid\":" json_quote(fields[4]) \
                        ",\"processCount\":" sprintf("%.0f", fields[5] + 0) \
                        ",\"ratio\":" json_number(fields[6]) "}"
                    separator["C"] = ","
                } else if (fields[1] == "M") {
                    mem_json = mem_json separator["M"] "{\"name\":" json_quote(fields[2]) \
                        ",\"value\":" json_quote(fields[3]) \
                        ",\"pid\":" json_quote(fields[4]) \
                        ",\"processCount\":" sprintf("%.0f", fields[5] + 0) \
                        ",\"ratio\":" json_number(fields[6]) "}"
                    separator["M"] = ","
                }
            }
            suffix = ""
            if (include_ready)
                suffix = ",\"cpu_ready\":" (cpu_ready ? "true" : "false") \
                         ",\"mem_ready\":" (mem_ready ? "true" : "false")
            return "{\"cpu\":" cpu_json "],\"mem\":" mem_json "]" suffix "}"
        }

        # Production combined path: build shared identity/IDE maps once and
        # classify CPU and RAM groups together in a single process-row pass.
        # The established per-metric implementation remains available as a
        # compatibility fallback through TOP_APPS_COMBINED_SINGLE_PASS=0.
        function aggregate_both_single_pass( i, j, name, root_group, cgroup,
                                             ide_group, parent, parent_name,
                                             next_parent, depth, browser_group,
                                             cpu_group, mem_group, group, value,
                                             pid, formatted_value, ratio, label,
                                             cpu_output, mem_output, fields, pct, rest) {
            clear_array(pid_name); clear_array(pid_parent); clear_array(pid_ide_group)
            if (lazy_ide_cgroup) {
                clear_array(pid_cgroup); clear_array(pid_ide_resolved)
            }
            clear_array(cgroup_ide_group); clear_array(cgroup_ambiguous)
            clear_array(cpu_seen); clear_array(cpu_order); clear_array(cpu_count)
            clear_array(cpu_total); clear_array(cpu_best); clear_array(cpu_pid)
            clear_array(mem_seen); clear_array(mem_order); clear_array(mem_count)
            clear_array(mem_total); clear_array(mem_best); clear_array(mem_pid)
            clear_array(out_value); clear_array(out_row)
            cpu_group_count = 0
            mem_group_count = 0
            out_count = 0
            cpu_visible_used = 0

            # First pass builds PID/PPID ancestry and detects IDE roots/cgroups.
            for (i = 1; i <= row_count; i++) {
                pid_name[proc_pid[i]] = proc_name[i]
                pid_parent[proc_pid[i]] = proc_ppid[i]
                if (lazy_ide_cgroup) pid_cgroup[proc_pid[i]] = proc_cgroup[i]
                root_group = ide_root_group(proc_name[i], proc_cmdline[i])
                pid_ide_group[proc_pid[i]] = root_group
                cgroup = proc_cgroup[i]
                if (root_group != "" && cgroup != "" && cgroup != "-") {
                    if (cgroup_ambiguous[cgroup]) {
                        cgroup_ide_group[cgroup] = ""
                    } else if (!(cgroup in cgroup_ide_group)) {
                        cgroup_ide_group[cgroup] = root_group
                    } else if (cgroup_ide_group[cgroup] != root_group) {
                        cgroup_ide_group[cgroup] = ""
                        cgroup_ambiguous[cgroup] = 1
                    }
                }
            }

            # Legacy mode precomputes cgroup-inherited PID ownership in a
            # separate row pass. Lazy mode resolves the same mapping on demand
            # during grouping and caches each PID result.
            if (!lazy_ide_cgroup) {
                for (i = 1; i <= row_count; i++) {
                    cgroup = proc_cgroup[i]
                    if (pid_ide_group[proc_pid[i]] == "" && cgroup != "" && cgroup != "-" && !cgroup_ambiguous[cgroup])
                        pid_ide_group[proc_pid[i]] = cgroup_ide_group[cgroup]
                }
            }

            # One process-row pass updates independent CPU and RAM groups.
            # RAM intentionally does not inherit IDE grouping; only browser
            # isolated-content rows share their browser parent group.
            for (i = 1; i <= row_count; i++) {
                name = proc_name[i]
                cpu_group = name
                mem_group = name
                if (lazy_ide_cgroup) {
                    ide_group = resolve_pid_ide_group(proc_pid[i])
                    if (ide_group == "") ide_group = ide_ancestor_group_lazy(proc_ppid[i])
                } else {
                    ide_group = pid_ide_group[proc_pid[i]]
                    if (ide_group == "") ide_group = ide_ancestor_group(proc_ppid[i])
                }
                cgroup = proc_cgroup[i]
                if (ide_group == "" && cgroup != "" && cgroup != "-" && !cgroup_ambiguous[cgroup])
                    ide_group = cgroup_ide_group[cgroup]

                if (name ~ /^Isolated Web Co/) {
                    parent = proc_ppid[i]
                    browser_group = ""
                    for (depth = 0; depth < 32 && parent != "" && parent > 1; depth++) {
                        parent_name = pid_name[parent]
                        if (is_browser_root(parent_name)) {
                            browser_group = canonical_browser(parent_name)
                            break
                        }
                        next_parent = pid_parent[parent]
                        if (next_parent == "" || next_parent == parent) break
                        parent = next_parent
                    }
                    if (browser_group != "") {
                        cpu_group = browser_group
                        mem_group = browser_group
                    } else if (ide_group != "") {
                        cpu_group = ide_group
                    }
                } else if (is_browser_root(name)) {
                    cpu_group = canonical_browser(name)
                    mem_group = cpu_group
                } else if (ide_group != "") {
                    cpu_group = ide_group
                }

                if (!(cpu_group in cpu_seen)) {
                    cpu_seen[cpu_group] = 1
                    cpu_order[++cpu_group_count] = cpu_group
                    cpu_count[cpu_group] = 0
                }
                cpu_total[cpu_group] += proc_cpu[i]
                cpu_count[cpu_group]++
                if (cpu_count[cpu_group] == 1 || proc_cpu[i] > cpu_best[cpu_group]) {
                    cpu_best[cpu_group] = proc_cpu[i]
                    cpu_pid[cpu_group] = proc_pid[i]
                }

                if (!(mem_group in mem_seen)) {
                    mem_seen[mem_group] = 1
                    mem_order[++mem_group_count] = mem_group
                    mem_count[mem_group] = 0
                }
                mem_total[mem_group] += proc_rss[i]
                mem_count[mem_group]++
                if (mem_count[mem_group] == 1 || proc_rss[i] > mem_best[mem_group]) {
                    mem_best[mem_group] = proc_rss[i]
                    mem_pid[mem_group] = proc_pid[i]
                }
            }

            # Rank and format CPU groups using the same tie-breaker and limits.
            for (j = 1; j <= cpu_group_count; j++) {
                group = cpu_order[j]
                value = cpu_total[group]
                if (value <= 0) continue
                formatted_value = sprintf("%.4f", value)
                out_count++
                out_value[out_count] = formatted_value + 0
                out_row[out_count] = sprintf("%s\t%s\t%d\t%s", group, formatted_value, cpu_count[group], cpu_pid[group])
            }
            if (out_count > 1) quicksort(1, out_count)
            cpu_output = ""
            for (j = 1; j <= out_count; j++) {
                if (cpu_row_limit > 0 && j > cpu_row_limit) break
                split(out_row[j], fields, "\t")
                value = fields[2] + 0
                ratio = (cpu_capacity > 0 && value > 0) ? value / cpu_capacity : 0
                if (ratio < 0) ratio = 0
                if (ratio > 1) ratio = 1
                label = sprintf("%.1f%%", ratio * 100)
                cpu_visible_used += value
                cpu_output = cpu_output "C\t" fields[1] "\t" label "\t" fields[4] "\t" fields[3] "\t" sprintf("%.4f", ratio) "\n"
            }
            if (cpu_remainder_load != "") {
                pct = cpu_remainder_load + 0
                if (pct < 0) pct = 0
                if (pct > 100) pct = 100
                rest = pct * cpu_capacity / 100 - cpu_visible_used
                if (rest < 0.05) rest = 0
                if (rest > 0) {
                    ratio = (cpu_capacity > 0) ? rest / cpu_capacity : 0
                    if (ratio < 0) ratio = 0
                    if (ratio > 1) ratio = 1
                    label = sprintf("%.1f%%", ratio * 100)
                    cpu_output = cpu_output "C\t" cpu_remainder_label "\t" label "\t0\t1\t" sprintf("%.4f", ratio) "\n"
                }
            }

            # Reuse ranking scratch arrays for RAM; group totals remain
            # independent and were collected during the same process-row pass.
            clear_array(out_value); clear_array(out_row)
            out_count = 0
            for (j = 1; j <= mem_group_count; j++) {
                group = mem_order[j]
                value = mem_total[group]
                formatted_value = sprintf("%.4f", value)
                out_count++
                out_value[out_count] = formatted_value + 0
                out_row[out_count] = sprintf("%s\t%s\t%d\t%s", group, formatted_value, mem_count[group], mem_pid[group])
            }
            if (out_count > 1) quicksort(1, out_count)
            mem_output = ""
            for (j = 1; j <= out_count; j++) {
                if (j > 5) break
                split(out_row[j], fields, "\t")
                value = fields[2] + 0
                ratio = (total_memory_kib > 0 && value > 0) ? value / total_memory_kib : 0
                if (ratio < 0) ratio = 0
                if (ratio > 1) ratio = 1
                if (value >= 1048576) label = sprintf("%.1f Gb", value / 1048576)
                else if (value >= 1024) label = sprintf("%.1f Mb", value / 1024)
                else label = sprintf("%.0f Kb", value)
                mem_output = mem_output "M\t" fields[1] "\t" label "\t" fields[4] "\t" fields[3] "\t" sprintf("%.4f", ratio) "\n"
            }
            return cpu_output mem_output
        }
        BEGIN {
            if (direct_json) {
                for (i = 1; i < 32; i++) control_escape[sprintf("%c", i)] = sprintf("\\u%04x", i)
                control_escape[sprintf("%c", 8)] = "\\b"
                control_escape[sprintf("%c", 9)] = "\\t"
                control_escape[sprintf("%c", 10)] = "\\n"
                control_escape[sprintf("%c", 12)] = "\\f"
                control_escape[sprintf("%c", 13)] = "\\r"
                control_escape[sprintf("%c", 127)] = "\\u007f"
            }
        }
        NF >= 5 {
            i = ++row_count
            proc_name[i] = $1
            proc_cpu[i] = $2 + 0
            proc_rss[i] = $3 + 0
            proc_pid[i] = $4
            proc_ppid[i] = $5
            if (NF >= 7) {
                proc_cgroup[i] = $6
                proc_cmdline[i] = ($7 == "-" ? "" : $7)
            } else {
                proc_cgroup[i] = "-"
                proc_cmdline[i] = (NF >= 6 ? $6 : "")
            }
        }
        END {
            if (direct_json) {
                printf "%s\n", encode_combined_json(aggregate_both_single_pass(), cpu_ready, mem_ready, include_ready)
            } else if (row_count > 0) {
                if (single_pass)
                    printf "%s", aggregate_both_single_pass()
                else {
                    printf "%s", aggregate_metric("cpu", cpu_row_limit, cpu_capacity, cpu_remainder_load, cpu_remainder_label, "C")
                    printf "%s", aggregate_metric("mem", 5, total_memory_kib, "", "", "M")
                }
            }
        }
    '
}

# Return the machine's available CPU capacity expressed as percent of one core
# per logical CPU. Per-process CPU values are also expressed per core and can
# exceed 100% when a process uses multiple cores.
get_cpu_capacity_percent() {
    local output_var="${1:-}"
    local online_path="${TOP_APPS_CPU_ONLINE:-/sys/devices/system/cpu/online}"
    local cpuinfo_path="${TOP_APPS_CPUINFO:-/proc/cpuinfo}" line token first last count=0 online_cpus='' result
    local -a ranges=()
    if [[ -n "$output_var" && ! "$output_var" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then return 2; fi

    # Linux exposes the online CPU set directly (for example 0-3,8,10-11).
    # Parse it in Bash rather than launching getconf on every widget refresh.
    if [[ -r "$online_path" ]] && IFS= read -r online_cpus < "$online_path"; then
        if [[ "$online_cpus" =~ ^[0-9]+(-[0-9]+)?(,[0-9]+(-[0-9]+)?)*$ ]]; then
            IFS=',' read -r -a ranges <<< "$online_cpus"
            for token in "${ranges[@]}"; do
                if [[ "$token" == *-* ]]; then
                    first="${token%%-*}"
                    last="${token#*-}"
                    (( 10#$last >= 10#$first )) || { count=0; break; }
                    ((count += 10#$last - 10#$first + 1))
                else
                    ((count += 1))
                fi
            done
        fi
    fi

    if (( count <= 0 )); then
        if _top_apps_profile_enabled; then _top_apps_profile_exec getconf; fi
        online_cpus="$(getconf _NPROCESSORS_ONLN 2>/dev/null || true)"
        if [[ "$online_cpus" =~ ^[1-9][0-9]*$ ]]; then
            count="$online_cpus"
        else
            # Keep the final fallback in Bash too; no AWK is needed just to
            # count processor records when sysfs and getconf are unavailable.
            count=0
            while IFS= read -r line; do
                [[ "$line" =~ ^processor[[:space:]]*: ]] && ((count += 1))
            done < "$cpuinfo_path" 2>/dev/null || true
        fi
    fi
    (( count > 0 )) || count=1
    result="$((count * 100)).0000"
    if [[ -n "$output_var" ]]; then
        printf -v "$output_var" '%s' "$result"
    else
        printf '%s' "$result"
    fi
}

# Return total physical memory in KiB, matching the RSS units produced above.
# /proc/meminfo is small; parse it with Bash built-ins rather than starting AWK
# for every widget refresh. An optional output variable avoids a subshell in
# the Top Apps polling path while the zero-argument stdout API remains available.
get_total_memory_kib() {
    local output_var="${1:-}" meminfo_path="${TOP_APPS_MEMINFO:-/proc/meminfo}" key value unit result='0'
    if [[ -n "$output_var" && ! "$output_var" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then return 2; fi
    while read -r key value unit _; do
        if [[ "$key" == "MemTotal:" && "$value" =~ ^[0-9]+$ && "$unit" == "kB" ]]; then
            result="$value"
            break
        fi
    done < "$meminfo_path" 2>/dev/null || true
    if [[ -n "$output_var" ]]; then
        printf -v "$output_var" '%s' "$result"
    else
        printf '%s' "$result"
    fi
}

# Express a value as a fraction of total system capacity. A process group can
# exceed physical capacity transiently (for example due to shared RSS accounting
# or CPU hotplug/sample jitter), so keep the visual bar in the expected 0..1 range.
calculate_resource_ratio() {
    local value="${1:-0}" capacity="${2:-0}"
    awk -v value="$value" -v capacity="$capacity" '
        BEGIN {
            value += 0
            capacity += 0
            ratio = (capacity > 0 && value > 0) ? value / capacity : 0
            if (ratio < 0) ratio = 0
            if (ratio > 1) ratio = 1
            printf "%.4f", ratio
        }
    '
}

# Format every row in one AWK process into compact TSV. The established JSON
# wrapper remains available below, while the combined CPU/RAM hot path encodes
# both formatted sections in one jq process.
format_top_apps_rows_tsv() {
    local rows="${1:-}" metric="${2:-cpu}" capacity="${3:-0}"
    if _top_apps_profile_enabled; then _top_apps_profile_exec awk; fi
    printf '%s\n' "$rows" | LC_ALL=C awk -F '\t' -v metric="$metric" -v capacity="$capacity" '
        BEGIN {
            capacity += 0
        }
        NF >= 4 {
            name = $1
            value = $2 + 0
            process_count = $3 + 0
            pid = $4
            ratio = (capacity > 0 && value > 0) ? value / capacity : 0
            if (ratio < 0) ratio = 0
            if (ratio > 1) ratio = 1

            if (metric == "mem") {
                if (value >= 1048576) label = sprintf("%.1f Gb", value / 1048576)
                else if (value >= 1024) label = sprintf("%.1f Mb", value / 1024)
                else label = sprintf("%.0f Kb", value)
            } else {
                # CPU value labels and bars both use the share of total online
                # CPU capacity (for example, 75% of one core on an 8-core
                # system is shown as 9.4% of total capacity).
                label = sprintf("%.1f%%", ratio * 100)
            }
            printf "%s\t%s\t%s\t%d\t%.4f\n", name, label, pid, process_count, ratio
        }
    '''
}

# Keep the established JSON helper for callers/tests that need one section.
# The live Top Apps poll uses the TSV-only helper for CPU and RAM and encodes
# both sections in one jq process below, rather than jq once per section plus a
# final jq to combine them.
format_top_apps_rows_json() {
    local formatted_rows=''
    formatted_rows="$(format_top_apps_rows_tsv "${1:-}" "${2:-cpu}" "${3:-0}")" || return 1
    printf '%s\n' "$formatted_rows" | jq -Rn '[inputs | select(length > 0) | split("\t") | {name:.[0], value:.[1], pid:.[2], processCount:(.[3]|tonumber), ratio:(.[4]|tonumber)}]'
}

# Encode the already formatted CPU/RAM rows into the final schema with one jq
# pass. This reduces the normal combined poll from three jq invocations (one
# per section plus the final object) to one. Empty or disabled sections remain
# empty arrays, exactly as before.
format_top_apps_payload_json() {
    local cpu_rows="${1:-}" mem_rows="${2:-}"
    local include_ready=0 cpu_ready="${3:-0}" mem_ready="${4:-0}"
    (( $# >= 3 )) && include_ready=1
    [[ "$cpu_ready" == "1" ]] || cpu_ready=0
    [[ "$mem_ready" == "1" ]] || mem_ready=0
    if _top_apps_profile_enabled; then _top_apps_profile_exec jq; fi
    jq -cn --arg cpu_rows "$cpu_rows" --arg mem_rows "$mem_rows" \
        --argjson include_ready "$include_ready" --argjson cpu_ready "$cpu_ready" --argjson mem_ready "$mem_ready" '
        def parse_rows($raw):
            if $raw == "" then []
            else
                $raw
                | split("\n")
                | map(select(length > 0) | split("\t") |
                    {name:.[0], value:.[1], pid:.[2], processCount:(.[3]|tonumber), ratio:(.[4]|tonumber)})
            end;
        {cpu: parse_rows($cpu_rows), mem: parse_rows($mem_rows)}
        + (if $include_ready == 1 then {cpu_ready:($cpu_ready == 1), mem_ready:($mem_ready == 1)} else {} end)
    '
}


# Read the last global CPU utilization sample stored alongside process counters.
# This is 0..100% of total system capacity, matching the CPU widget's semantics.
get_system_cpu_load_percent() {
    local output_var="${1:-}"
    local runtime_dir="${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}"
    local uid="${UID:-$(id -u)}"
    local state_file marker value whole result='0.0000'
    if [[ -n "$output_var" && ! "$output_var" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then
        return 2
    fi
    [[ -d "$runtime_dir" && -w "$runtime_dir" ]] || runtime_dir="/tmp"
    state_file="$runtime_dir/quickshell-top-apps-cpu-${uid}.tsv"
    if [[ ! -r "$state_file" ]]; then
        if [[ -n "$output_var" ]]; then
            printf -v "$output_var" '%s' "$result"
        else
            printf '%s\n' "$result"
        fi
        return 0
    fi

    # The state file is generated by this collector, and the L record already
    # contains a validated fixed-point percentage. Read it with Bash rather
    # than starting AWK on every Top Apps CPU poll.
    while IFS=$'\t' read -r marker value _; do
        [[ "$marker" == 'L' ]] || continue
        [[ "$value" =~ ^([0-9]+)([.][0-9]+)?$ ]] || continue
        whole="${BASH_REMATCH[1]}"
        while [[ ${#whole} -gt 1 && "$whole" == 0* ]]; do whole="${whole#0}"; done
        # The field is normally already formatted to four decimals by
        # calculate_system_load_percent. Keep defensive clamping for malformed
        # or manually edited state, with printf's locale fixed to a dot.
        if [[ ${#whole} -gt 3 ]] || (( 10#$whole >= 100 )); then
            result='100.0000'
        else
            local LC_NUMERIC=C
            printf -v result '%.4f' "$value"
            # Preserve AWK's historical lower bound even if a future writer
            # accidentally stores a signed number (the validation above rejects it).
            [[ "$result" =~ ^[0-9]+([.][0-9]+)?$ ]] || result='0.0000'
        fi
        break
    done < "$state_file"
    # Keep the stdout API for existing callers, while allowing the Top Apps
    # polling path to receive the value without a command-substitution subshell.
    if [[ -n "$output_var" ]]; then
        printf -v "$output_var" '%s' "$result"
    else
        printf '%s\n' "$result"
    fi
}

# Keep the four heaviest named apps and summarize all remaining system CPU
# capacity in a fifth row. The global /proc/stat counter includes work that can
# be absent from an interval process snapshot (short-lived workers, kernel time,
# and other processes outside the visible leaders).
add_system_cpu_remainder_row() {
    local top_rows="${1:-}" load_percent="${2:-0}" capacity="${3:-0}" label="${4:-Система/прочее}"
    # Keep user-provided labels safe for the tab-separated transport format.
    label="${label//$'\t'/ }"
    label="${label//$'\r'/ }"
    label="${label//$'\n'/ }"
    label="${label:0:64}"
    label="${label#"${label%%[![:space:]]*}"}"
    label="${label%"${label##*[![:space:]]}"}"
    [[ -n "$label" ]] || label='Система/прочее'

    # One AWK process can pass through the visible rows, total their CPU usage,
    # and append the remainder. Previously this helper launched four AWK
    # processes for every CPU Top Apps poll.
    if _top_apps_profile_enabled; then _top_apps_profile_exec awk; fi
    LC_ALL=C awk -F '\t' -v pct="$load_percent" -v capacity="$capacity" -v label="$label" '
        BEGIN {
            pct += 0
            capacity += 0
            if (pct < 0) pct = 0
            if (pct > 100) pct = 100
        }
        NF >= 4 {
            print $0
            used += $2 + 0
        }
        END {
            rest = pct * capacity / 100 - used
            if (rest < 0.05) rest = 0
            if (rest > 0) printf "%s\t%.4f\t1\t0\n", label, rest
        }
    ' <<< "$top_rows"
}

# CPU hot path variant: format the already-ranked application rows and append
# the unaccounted system CPU row in the same AWK process. The previous pipeline
# used one AWK to append the remainder and another to format every row. Keep
# add_system_cpu_remainder_row() and format_top_apps_rows_tsv() as standalone
# compatibility helpers for callers/tests that need either operation alone.
format_top_apps_cpu_rows_with_remainder_tsv() {
    local rows="${1:-}" load_percent="${2:-0}" capacity="${3:-0}" label="${4:-Система/прочее}"
    label="${label//$'\t'/ }"
    label="${label//$'\r'/ }"
    label="${label//$'\n'/ }"
    label="${label:0:64}"
    label="${label#"${label%%[![:space:]]*}"}"
    label="${label%"${label##*[![:space:]]}"}"
    [[ -n "$label" ]] || label='Система/прочее'

    if _top_apps_profile_enabled; then _top_apps_profile_exec awk; fi
    printf '%s\n' "$rows" | LC_ALL=C awk -F '\t' \
        -v pct="$load_percent" -v capacity="$capacity" -v label="$label" '
        BEGIN {
            pct += 0
            capacity += 0
            if (pct < 0) pct = 0
            if (pct > 100) pct = 100
        }
        NF >= 4 {
            name = $1
            value = $2 + 0
            process_count = $3 + 0
            pid = $4
            used += value
            ratio = (capacity > 0 && value > 0) ? value / capacity : 0
            if (ratio < 0) ratio = 0
            if (ratio > 1) ratio = 1
            label_value = sprintf("%.1f%%", ratio * 100)
            row[++row_count] = sprintf("%s\t%s\t%s\t%d\t%.4f", name, label_value, pid, process_count, ratio)
        }
        END {
            for (i = 1; i <= row_count; i++) print row[i]
            rest = pct * capacity / 100 - used
            if (rest < 0.05) rest = 0
            if (rest > 0) {
                ratio = (capacity > 0) ? rest / capacity : 0
                if (ratio < 0) ratio = 0
                if (ratio > 1) ratio = 1
                label_value = sprintf("%.1f%%", ratio * 100)
                printf "%s\t%s\t0\t1\t%.4f\n", label, label_value, ratio
            }
        }
    '
}

# A CPU Top Apps sample is presentation-ready only after two aggregate CPU
# counter snapshots have been compared. The first poll establishes the baseline
# and intentionally produces no CPU ranking; the persisted L record marks a
# completed interval without changing the process-row API.
top_apps_cpu_sample_ready() {
    local runtime_dir="${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}"
    local uid="${UID:-$(id -u)}" state_file marker
    [[ -d "$runtime_dir" && -w "$runtime_dir" ]] || runtime_dir="/tmp"
    state_file="$runtime_dir/quickshell-top-apps-cpu-${uid}.tsv"
    [[ -r "$state_file" ]] || return 1
    while IFS=$'\t' read -r marker _; do
        [[ "$marker" == "L" ]] && return 0
    done < "$state_file"
    return 1
}

# CPU can either show the four heaviest named groups plus an aggregate system
# remainder, or the traditional five application groups. RAM always shows its
# five largest application groups. Bars and CPU labels use total system capacity.
get_top_apps() {
    # The additional options default to enabled/the historical label so old
    # callers retain the v670 output until they explicitly opt out.
    local want_cpu="${1:-1}" want_mem="${2:-1}"
    local show_remainder="${3:-1}" remainder_label="${4:-Система/прочее}"
    [[ "$want_cpu" == "1" ]] || want_cpu=0
    [[ "$want_mem" == "1" ]] || want_mem=0
    [[ "$show_remainder" == "1" ]] || show_remainder=0

    local snapshot='' snapshot_succeeded=0 cpu_ready=0 mem_ready=0
    local cpu_capacity='' total_memory_kib='' system_cpu_load_pct='0.0000'
    local cpu_formatted_rows='' mem_formatted_rows=''
    local profile_total_start=0 profile_total_end=0 profile_snapshot_start=0 profile_snapshot_end=0
    local profile_aggregate_start=0 profile_aggregate_end=0
    local profile_json_start=0 profile_json_end=0
    local profile_mem_aggregate_start=0 profile_mem_aggregate_end=0
    local profile_mem_total_start=0 profile_mem_total_end=0
    local profile_combined_aggregate_start=0 profile_combined_aggregate_end=0
    local profile_enabled=0
    # The KDE A/B benchmark confirmed a small but repeatable median and p95
    # improvement for one shared process-row pass. Keep an explicit opt-out
    # for diagnostics or compatibility checks; default to the faster path.
    local combined_single_pass="${TOP_APPS_COMBINED_SINGLE_PASS:-1}"
    [[ "$combined_single_pass" == "1" ]] || combined_single_pass=0
    [[ -n "${TOP_APPS_PROFILE_FILE:-}" && -n "${TOP_APPS_PROFILE_RUN_ID:-}" ]] && profile_enabled=1

    if (( profile_enabled )); then _top_apps_profile_clock profile_total_start; fi
    if [[ "$want_cpu" == "1" || "$want_mem" == "1" ]]; then
        if (( profile_enabled )); then _top_apps_profile_clock profile_snapshot_start; fi
        if snapshot="$(get_process_snapshot "$want_cpu")"; then
            if [[ "$want_mem" == "1" ]]; then mem_ready=1; fi
            if [[ "$want_cpu" == "1" ]] && top_apps_cpu_sample_ready; then cpu_ready=1; fi
        else
            snapshot=''
        fi
        if (( profile_enabled )); then _top_apps_profile_clock profile_snapshot_end; fi
        if (( profile_enabled && profile_snapshot_end >= profile_snapshot_start && profile_snapshot_start > 0 )); then
            _top_apps_profile_record snapshot_total_us "$((profile_snapshot_end - profile_snapshot_start))"
        fi
    fi
    if [[ "$want_cpu" == "1" && "$want_mem" == "1" ]]; then
        local cpu_row_limit=5 cpu_remainder_load='' combined_rows=''
        local section row_name row_label row_pid row_count row_ratio combined_row
        # Direct JSON is the measured production default. Setting this to 0
        # restores the byte-identical TSV -> Bash -> jq compatibility path.
        local direct_json_mode="${TOP_APPS_DIRECT_JSON:-1}"
        [[ "$direct_json_mode" == "1" ]] || direct_json_mode=0
        if [[ "$direct_json_mode" == "1" && "$combined_single_pass" == "1" ]]; then
            if [[ "$show_remainder" == "1" ]]; then
                cpu_row_limit=4
                if [[ -n "$snapshot" ]]; then
                    get_system_cpu_load_percent system_cpu_load_pct
                    cpu_remainder_load="$system_cpu_load_pct"
                fi
            fi
            get_cpu_capacity_percent cpu_capacity
            if (( profile_enabled )); then _top_apps_profile_clock profile_mem_total_start; fi
            get_total_memory_kib total_memory_kib
            if (( profile_enabled )); then _top_apps_profile_clock profile_mem_total_end; fi
            if (( profile_enabled && profile_mem_total_end >= profile_mem_total_start && profile_mem_total_start > 0 )); then
                _top_apps_profile_record total_memory_read_us "$((profile_mem_total_end - profile_mem_total_start))"
            fi
            if (( profile_enabled )); then _top_apps_profile_clock profile_combined_aggregate_start; fi
            combined_rows="$(printf '%s\n' "$snapshot" | aggregate_process_payload_rows \
                "$cpu_row_limit" "$cpu_capacity" "$cpu_remainder_load" "$remainder_label" "$total_memory_kib" 0 1 0 1 \
                "$cpu_ready" "$mem_ready" 1)"
            if (( profile_enabled )); then _top_apps_profile_clock profile_combined_aggregate_end; fi
            if (( profile_enabled && profile_combined_aggregate_end >= profile_combined_aggregate_start && profile_combined_aggregate_start > 0 )); then
                _top_apps_profile_record combined_json_awk_us "$((profile_combined_aggregate_end - profile_combined_aggregate_start))"
            fi
            if (( profile_enabled )); then _top_apps_profile_clock profile_total_end; fi
            if (( profile_enabled && profile_total_end >= profile_total_start && profile_total_start > 0 )); then
                _top_apps_profile_record top_apps_total_us "$((profile_total_end - profile_total_start))"
            fi
            printf '%s\n' "$combined_rows"
            return 0
        fi
        if [[ "$show_remainder" == "1" ]]; then
            cpu_row_limit=4
            if [[ -n "$snapshot" ]]; then
                get_system_cpu_load_percent system_cpu_load_pct
                cpu_remainder_load="$system_cpu_load_pct"
            fi
        fi
        get_cpu_capacity_percent cpu_capacity
        if (( profile_enabled )); then _top_apps_profile_clock profile_mem_total_start; fi
        get_total_memory_kib total_memory_kib
        if (( profile_enabled )); then _top_apps_profile_clock profile_mem_total_end; fi
        if (( profile_enabled && profile_mem_total_end >= profile_mem_total_start && profile_mem_total_start > 0 )); then
            _top_apps_profile_record total_memory_read_us "$((profile_mem_total_end - profile_mem_total_start))"
        fi
        if (( profile_enabled )); then _top_apps_profile_clock profile_combined_aggregate_start; fi
        combined_rows="$(printf '%s\n' "$snapshot" | aggregate_process_payload_rows \
            "$cpu_row_limit" "$cpu_capacity" "$cpu_remainder_load" "$remainder_label" "$total_memory_kib" 0 "$combined_single_pass")"
        if (( profile_enabled )); then _top_apps_profile_clock profile_combined_aggregate_end; fi
        if (( profile_enabled && profile_combined_aggregate_end >= profile_combined_aggregate_start && profile_combined_aggregate_start > 0 )); then
            _top_apps_profile_record combined_aggregate_awk_us "$((profile_combined_aggregate_end - profile_combined_aggregate_start))"
        fi
        while IFS=$'\t' read -r section row_name row_label row_pid row_count row_ratio; do
            case "$section" in
                C)
                    combined_row="${row_name}"$'\t'"${row_label}"$'\t'"${row_pid}"$'\t'"${row_count}"$'\t'"${row_ratio}"
                    if [[ -n "$cpu_formatted_rows" ]]; then cpu_formatted_rows+=$'\n'; fi
                    cpu_formatted_rows+="$combined_row"
                    ;;
                M)
                    combined_row="${row_name}"$'\t'"${row_label}"$'\t'"${row_pid}"$'\t'"${row_count}"$'\t'"${row_ratio}"
                    if [[ -n "$mem_formatted_rows" ]]; then mem_formatted_rows+=$'\n'; fi
                    mem_formatted_rows+="$combined_row"
                    ;;
            esac
        done <<< "$combined_rows"
    else
    if [[ "$want_cpu" == "1" ]]; then
        local cpu_row_limit=5 cpu_remainder_load=''
        get_cpu_capacity_percent cpu_capacity
        if [[ "$show_remainder" == "1" ]]; then
            cpu_row_limit=4
            if [[ -n "$snapshot" ]]; then
                get_system_cpu_load_percent system_cpu_load_pct
                cpu_remainder_load="$system_cpu_load_pct"
            fi
        fi
        if (( profile_enabled )); then _top_apps_profile_clock profile_aggregate_start; fi
        # Grouping, ranking, visible-row formatting and optional remainder are
        # performed by one AWK process. This mirrors the established RAM fast
        # path and avoids an extra process plus a complete TSV round-trip.
        cpu_formatted_rows="$(printf '%s\n' "$snapshot" | aggregate_process_rows cpu "$cpu_row_limit" \
            "$cpu_capacity" "$cpu_remainder_load" "$remainder_label")"
        if (( profile_enabled )); then _top_apps_profile_clock profile_aggregate_end; fi
        if (( profile_enabled && profile_aggregate_end >= profile_aggregate_start && profile_aggregate_start > 0 )); then
            _top_apps_profile_record aggregate_format_awk_us "$((profile_aggregate_end - profile_aggregate_start))"
        fi
    fi

    if [[ "$want_mem" == "1" ]]; then
        if (( profile_enabled )); then _top_apps_profile_clock profile_mem_total_start; fi
        get_total_memory_kib total_memory_kib
        if (( profile_enabled )); then _top_apps_profile_clock profile_mem_total_end; fi
        if (( profile_enabled && profile_mem_total_end >= profile_mem_total_start && profile_mem_total_start > 0 )); then
            _top_apps_profile_record total_memory_read_us "$((profile_mem_total_end - profile_mem_total_start))"
        fi
        if (( profile_enabled )); then _top_apps_profile_clock profile_mem_aggregate_start; fi
        mem_formatted_rows="$(printf '%s\n' "$snapshot" | aggregate_process_rows mem 5 "$total_memory_kib")"
        if (( profile_enabled )); then _top_apps_profile_clock profile_mem_aggregate_end; fi
        if (( profile_enabled && profile_mem_aggregate_end >= profile_mem_aggregate_start && profile_mem_aggregate_start > 0 )); then
            _top_apps_profile_record ram_aggregate_format_awk_us "$((profile_mem_aggregate_end - profile_mem_aggregate_start))"
        fi
    fi

    fi
    if (( profile_enabled )); then _top_apps_profile_clock profile_json_start; fi
    format_top_apps_payload_json "$cpu_formatted_rows" "$mem_formatted_rows" "$cpu_ready" "$mem_ready"
    if (( profile_enabled )); then _top_apps_profile_clock profile_json_end; fi
    if (( profile_enabled && profile_json_end >= profile_json_start && profile_json_start > 0 )); then
        _top_apps_profile_record json_jq_us "$((profile_json_end - profile_json_start))"
    fi
    if (( profile_enabled )); then _top_apps_profile_clock profile_total_end; fi
    if (( profile_enabled && profile_total_end >= profile_total_start && profile_total_start > 0 )); then
        _top_apps_profile_record top_apps_total_us "$((profile_total_end - profile_total_start))"
    fi
}
