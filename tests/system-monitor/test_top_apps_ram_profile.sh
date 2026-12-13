#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TARGET="$ROOT/scripts/diagnostics/profile-top-apps-ram"
fail() { printf 'Top Apps RAM profiling: FAIL: %s\n' "$1" >&2; exit 1; }

[[ -x "$TARGET" ]] || fail 'RAM profiler is missing or not executable'
"$TARGET" --help | grep -Fq 'TOP_APPS_RAM_PROFILE_RUNS' || fail 'help does not expose run-count controls'

work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir -m 700 "$work/tmp"
TMPDIR="$work/tmp" TOP_APPS_RAM_PROFILE_RUNS=2 TOP_APPS_RAM_PROFILE_WARMUPS=1 \
    "$TARGET" > "$work/report.txt" 2> "$work/stderr.txt" \
    || fail 'RAM profiler failed on the current process table'

for metric in ps_ms ram_proc_scan_awk_ms snapshot_total_ms total_memory_read_ms \
    ram_aggregate_format_awk_ms json_jq_ms top_apps_total_ms; do
    grep -Eq "^[[:space:]]*$metric[[:space:]]+[0-9]" "$work/report.txt" \
        || fail "profile report is missing $metric"
done
grep -Fq 'ram_process_rows' "$work/report.txt" || fail 'profile report is missing RAM process-row counts'
grep -Fq 'External command launches:' "$work/report.txt" || fail 'external command invocation count is missing'
for command in ps awk jq flock mv; do
    grep -Eq "^[[:space:]]+$command[[:space:]]+[0-9]" "$work/report.txt" \
        || fail "external invocation breakdown is missing $command"
done
! grep -Eq '^[[:space:]]+mktemp[[:space:]]+[0-9]' "$work/report.txt" \
    || fail 'normal RAM polling still launches mktemp for its snapshot workspace'
! grep -Eq '^[[:space:]]+rm[[:space:]]+[0-9]' "$work/report.txt" \
    || fail 'normal RAM polling still launches rm for the state path consumed by mv'
awk_count="$(awk '$1 == "awk" { print $2 + 0 }' "$work/report.txt")"
[[ -n "$awk_count" ]] || fail 'external awk invocation breakdown is missing'
awk -v count="$awk_count" 'BEGIN { exit !(count <= 3.1) }' \
    || fail "RAM hot path uses too many AWK launches: $awk_count"
[[ -z "$(find "$work/tmp" -mindepth 1 -maxdepth 1 -print -quit)" ]] \
    || fail 'profiler left temporary state behind'

if TOP_APPS_RAM_PROFILE_RUNS=0 TOP_APPS_RAM_PROFILE_WARMUPS=0 "$TARGET" >/dev/null 2>&1; then
    fail 'zero measured runs were accepted'
fi

# RAM-only mode must profile its scan without reading per-PID stat counters.
profile_log="$work/ram-profile.tsv"
mkdir -m 700 "$work/runtime"
env XDG_RUNTIME_DIR="$work/runtime" TOP_APPS_PROFILE_FILE="$profile_log" \
    TOP_APPS_PROFILE_RUN_ID=ram-contract bash -c '
        source "$1"
        get_top_apps 0 1 0 >/dev/null
    ' _ "$ROOT/scripts/system_monitor.d/top_apps.sh" \
    || fail 'RAM-only collector failed with opt-in profiling enabled'
grep -Fq $'ram-contract\tram_process_rows\t' "$profile_log" \
    || fail 'RAM-only process scan did not report row count'
! grep -Fq $'ram-contract\tproc_stat_reads\t' "$profile_log" \
    || fail 'RAM-only mode unexpectedly read per-process stat counters'

# Force the procfs timing path with EPOCHREALTIME unset, matching older Bash.
env -i PATH="$PATH" HOME="${HOME:-/tmp}" LC_ALL=C TMPDIR="$work/tmp" \
    TARGET_PATH="$TARGET" TOP_APPS_PROFILE_FORCE_UPTIME=1 \
    TOP_APPS_RAM_PROFILE_RUNS=1 TOP_APPS_RAM_PROFILE_WARMUPS=0 \
    "$BASH" --noprofile --norc -c 'unset EPOCHREALTIME; source "$TARGET_PATH"' \
    > "$work/uptime.txt" 2> "$work/uptime.err" \
    || fail 'RAM profiler failed with EPOCHREALTIME unset and procfs clock forced'
grep -Fq 'Clock: /proc/uptime (monotonic, 10 ms resolution)' "$work/uptime.txt" \
    || fail 'RAM profiler did not select procfs monotonic clock'
grep -Eq '^[[:space:]]*ram_proc_scan_awk_ms[[:space:]]+[0-9]' "$work/uptime.txt" \
    || fail 'RAM profiler omitted internal timing with procfs clock'

echo 'Top Apps RAM stage timings, process-row counts, external launch inventory and clock fallbacks: OK'
