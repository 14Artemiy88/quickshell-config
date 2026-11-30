#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
PROFILE="$ROOT/scripts/diagnostics/profile-top-apps-cpu"
BENCHMARK="$ROOT/scripts/diagnostics/benchmark-system-monitor"
fail() { printf 'Diagnostic clock compatibility v1644: FAIL: %s\n' "$1" >&2; exit 1; }

[[ -x "$PROFILE" && -x "$BENCHMARK" ]] || fail 'diagnostic tools are missing or not executable'
command -v date >/dev/null 2>&1 || fail 'date is unavailable for compatibility fallback'
date_probe="$(date +%s%N 2>/dev/null || true)"
[[ "$date_probe" =~ ^[0-9]{19}$ ]] || fail 'test environment does not provide GNU date nanosecond timestamps'

work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir -m 700 "$work/tmp"

# Simulate Bash 4.x by unsetting the Bash 5-only EPOCHREALTIME variable in
# the shell that sources the script. The profiling hooks use the same shell.
TARGET_PATH="$PROFILE" TMPDIR="$work/tmp" TOP_APPS_CPU_PROFILE_RUNS=1 \
TOP_APPS_CPU_PROFILE_WARMUPS=0 bash -c 'unset EPOCHREALTIME; source "$TARGET_PATH"' \
    > "$work/profile.txt" 2> "$work/profile.err" \
    || fail 'Top Apps profiler did not run with EPOCHREALTIME unset'
grep -Fq 'Clock: GNU date +%s%N fallback' "$work/profile.txt" \
    || fail 'Top Apps profiler did not report the older-Bash clock fallback'
grep -Fq 'internal stage timings are omitted' "$work/profile.txt" \
    || fail 'Top Apps profiler does not disable internal timing under the fallback clock'
grep -Fq 'Diagnostic clock launches (excluded above): 2.00 date per poll' "$work/profile.txt" \
    || fail 'whole-call fallback should use exactly two date clock reads per poll'
grep -Eq 'top_apps_total_ms[[:space:]]+[0-9]' "$work/profile.txt" \
    || fail 'Top Apps profile did not produce timing samples with fallback clock'
! grep -Eq '^[[:space:]]*(ps|proc_walk|snapshot_awk|snapshot_total|aggregate_awk|remainder_awk|format_awk|json_jq)_ms[[:space:]]' "$work/profile.txt" \
    || fail 'fallback profile emitted per-stage timings contaminated by date subprocesses'
grep -Fq 'process_rows' "$work/profile.txt" || fail 'fallback profile lost process-row counters when stage timings were disabled'
grep -Fq 'proc_stat_reads' "$work/profile.txt" || fail 'fallback profile lost /proc stat read counters'

# The full System Monitor benchmark must use the same fallback for its outer
# wall-time samples. A stub collector keeps this test independent of modules.
project="$work/project"
mkdir -p "$project/scripts/diagnostics"
cp "$BENCHMARK" "$project/scripts/diagnostics/benchmark-system-monitor"
cat > "$project/scripts/system_monitor" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$BENCH_CALL_LOG"
STUB
chmod +x "$project/scripts/system_monitor"
export BENCH_CALL_LOG="$work/benchmark-calls.log"
TARGET_PATH="$project/scripts/diagnostics/benchmark-system-monitor" \
SYSTEM_MONITOR_BENCH_RUNS=1 SYSTEM_MONITOR_BENCH_WARMUPS=0 \
bash -c 'unset EPOCHREALTIME; source "$TARGET_PATH"' \
    > "$work/benchmark.txt" 2> "$work/benchmark.err" \
    || fail 'System Monitor benchmark did not run with EPOCHREALTIME unset'
grep -Fq 'Clock: GNU date +%s%N fallback' "$work/benchmark.txt" \
    || fail 'System Monitor benchmark did not report the older-Bash clock fallback'
grep -Fq 'compare runs using the same clock source' "$work/benchmark.txt" \
    || fail 'System Monitor benchmark does not explain fallback clock jitter'
grep -Fq 'Configured enabled' "$work/benchmark.txt" \
    || fail 'System Monitor benchmark did not complete all modes'
[[ "$(wc -l < "$BENCH_CALL_LOG")" -eq 7 ]] \
    || fail 'System Monitor benchmark did not execute the six baseline and configured modes'

# Keep timing fallback confined to opt-in diagnostics; normal polling must not
# acquire a date invocation or new mandatory dependency.
grep -Fq 'TOP_APPS_PROFILE_FILE' "$ROOT/scripts/system_monitor.d/top_apps.sh" \
    || fail 'Top Apps profiler opt-in gate is missing'
grep -Fq 'Bash 5 exposes EPOCHREALTIME' "$ROOT/scripts/system_monitor.d/top_apps.sh" \
    || fail 'collector clock fallback documentation is missing'
normal_report="$work/profile-builtin.txt"
TOP_APPS_CPU_PROFILE_RUNS=1 TOP_APPS_CPU_PROFILE_WARMUPS=0 \
    "$PROFILE" > "$normal_report" 2>/dev/null \
    || fail 'Top Apps profiler failed with the Bash builtin clock available'
grep -Fq 'Clock: Bash EPOCHREALTIME (builtin)' "$normal_report" \
    || fail 'Bash 5 did not retain its builtin clock fast path'
! grep -Fq 'Diagnostic clock launches' "$normal_report" \
    || fail 'Bash builtin clock unexpectedly launched date helpers'

printf 'Older-Bash date clock fallback, Bash builtin fast path, profile launch accounting and benchmark compatibility: OK\n'
