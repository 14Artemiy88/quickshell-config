#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { echo "Top Apps Bash state counter read: FAIL: $*" >&2; exit 1; }
source "$ROOT/scripts/system_monitor.d/top_apps.sh"

# The production snapshot parser should read the previous S record with Bash,
# not spawn AWK just to extract two fields from its own small state file.
body="$(sed -n '/^_get_process_snapshot_unlocked() {/,/^}/p' "$ROOT/scripts/system_monitor.d/top_apps.sh")"
grep -Fq 'read -r state_marker state_a state_b _;' <<< "$body" || fail 'Bash state-file reader is missing'
! grep -Fq 'previous_system_counters="$(awk' <<< "$body" || fail 'AWK subprocess still parses previous system counters'
grep -Fq 'C) previous_clk_tck="$state_a"' <<< "$body" || fail 'cached CLK_TCK state record is not read'
grep -Fq 'P) break ;;' <<< "$body" || fail 'Bash state reader does not stop before per-process records'
grep -Fq 'clk_tck="$previous_clk_tck"' <<< "$body" || fail 'cached CLK_TCK is not reused'
grep -Fq "printf 'B\\t%s\\n' \"\$page_size\" >> \"\$next_state\"" <<< "$body" || fail 'kernel page size is not persisted in the next state' 
# Once a baseline exists, use the state file directly: no steady-state
# `cat` copy or third temporary file is needed. The lock held by the caller
# guarantees the previous state is not replaced during this read.
[[ "$body" == *'previous_file="$state_file"'* ]] || fail 'existing state file is not used directly as previous sample'
! grep -Fq 'cat -- "$state_file" > "$previous_file"' <<< "$body" || fail 'state file is still copied through cat on every poll'
# CPU snapshots now load prior PID counters and calculate the new sample in
# one AWK pass, appending each valid PID baseline to the next state file.
grep -Fq 'calculate_process_cpu_snapshot_from_procfs' <<< "$body" || fail 'direct procfs CPU process scanner is not used'
grep -Fq 'previous_start[previous_fields[2]] = previous_fields[3]' "$ROOT/scripts/system_monitor.d/top_apps.sh" || fail 'AWK scanner does not restore prior PID starttimes'
grep -Fq 'printf "P\t%s\t%s\t%.0f\n", pid, start, ticks >> next_state' "$ROOT/scripts/system_monitor.d/top_apps.sh" || fail 'AWK scanner does not append the next PID baseline'
! grep -Fq 'current_file=' <<< "$body" || fail 'obsolete intermediate current snapshot file remains'

# Exercise the same record layout and validation used by the collector.
fixture="$(mktemp)"
trap 'rm -f "$fixture"' EXIT
printf 'T\t1200\nC\t100\nB\t4096\nS\t98765\t123456\nL\t80.0000\nP\t42\t100\t300\nS\t1\t2\n' > "$fixture"
previous_system_counters=''
previous_clk_tck=''
previous_page_size=''
records_before_pid=0
while IFS=$'\t' read -r state_marker state_a state_b _; do
    case "$state_marker" in
        S) previous_system_counters="$state_a $state_b" ;;
        C) previous_clk_tck="$state_a" ;;
        B) previous_page_size="$state_a" ;;
        P) break ;;
    esac
    ((records_before_pid += 1))
done < "$fixture"
[[ "$previous_system_counters" == '98765 123456' ]] || fail "unexpected counters: $previous_system_counters"
[[ "$previous_clk_tck" == '100' ]] || fail "unexpected CLK_TCK: $previous_clk_tck"
[[ "$previous_page_size" == '4096' ]] || fail "unexpected page size: $previous_page_size"
[[ "$records_before_pid" == 5 ]] || fail "state reader did not stop at first PID record: $records_before_pid records"
[[ "$previous_system_counters" =~ ^([0-9]+)[[:space:]]+([0-9]+)$ ]] || fail 'valid counters rejected'
[[ "${BASH_REMATCH[1]} ${BASH_REMATCH[2]}" == '98765 123456' ]] || fail 'counter fields changed'

# Older state files can contain only header records; they must still be read
# through EOF when no per-process P marker exists.
printf 'T\t1300\nC\t100\nB\t4096\nS\t111\t222\nL\t40.0000\n' > "$fixture"
previous_system_counters=''
previous_clk_tck=''
previous_page_size=''
while IFS=$'\t' read -r state_marker state_a state_b _; do
    case "$state_marker" in
        S) previous_system_counters="$state_a $state_b" ;;
        C) previous_clk_tck="$state_a" ;;
        B) previous_page_size="$state_a" ;;
        P) break ;;
    esac
done < "$fixture"
[[ "$previous_system_counters" == '111 222' ]] || fail 'legacy state without PID rows lost system counters'
[[ "$previous_clk_tck" == '100' ]] || fail 'legacy state without PID rows lost CLK_TCK'

echo 'Top Apps Bash state counter read: OK'
