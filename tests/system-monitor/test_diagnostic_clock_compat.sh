#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
PROFILE="$ROOT/scripts/diagnostics/profile-top-apps-cpu"
BENCHMARK="$ROOT/scripts/diagnostics/benchmark-system-monitor"
fail() { printf 'Diagnostic clock compatibility: FAIL: %s\n' "$1" >&2; exit 1; }

[[ -x "$PROFILE" && -x "$BENCHMARK" ]] || fail 'diagnostic tools are missing or not executable'
command -v date >/dev/null 2>&1 || fail 'date is unavailable for compatibility fallback'
date_probe="$(date +%s%N 2>/dev/null || true)"
[[ "$date_probe" =~ ^[0-9]{19}$ ]] || fail 'test environment does not provide GNU date nanosecond timestamps'

work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir -m 700 "$work/tmp"

# Simulate an older Bash by unsetting EPOCHREALTIME. The profiler should use
# monotonic /proc/uptime for internal timings without spawning date in hot paths.
env -i PATH="$PATH" HOME="${HOME:-/tmp}" LC_ALL=C \
    TARGET_PATH="$PROFILE" TMPDIR="$work/tmp" \
    TOP_APPS_CPU_PROFILE_RUNS=1 TOP_APPS_CPU_PROFILE_WARMUPS=0 \
    "$BASH" --noprofile --norc -c 'unset EPOCHREALTIME; source "$TARGET_PATH"' \
    > "$work/profile.txt" 2> "$work/profile.err" \
    || fail 'Top Apps profiler did not run with EPOCHREALTIME unset'
grep -Fq 'Clock: /proc/uptime (monotonic, 10 ms resolution)' "$work/profile.txt" \
    || fail 'Top Apps profiler did not select the monotonic procfs fallback'
grep -Fq 'internal stages use the monotonic /proc/uptime clock' "$work/profile.txt" \
    || fail 'Top Apps profiler did not enable internal timings on the procfs fallback'
grep -Eq '^[[:space:]]*(proc_inventory_ms|ps_ms)[[:space:]]+[0-9]' "$work/profile.txt" \
    || fail 'Top Apps profile did not produce inventory timing samples with procfs fallback'
! grep -Fq 'Diagnostic clock launches' "$work/profile.txt" \
    || fail 'procfs fallback unexpectedly launched date in the collector hot path'
grep -Fq 'process_rows' "$work/profile.txt" || fail 'fallback profile lost process-row counters'
grep -Fq 'proc_stat_reads' "$work/profile.txt" || fail 'fallback profile lost /proc stat read counters'

# GNU date remains a last-resort path when explicitly forced. It must stay
# whole-call-only and use exactly two date clock reads per measured poll.
env -i PATH="$PATH" HOME="${HOME:-/tmp}" LC_ALL=C \
    TARGET_PATH="$PROFILE" TMPDIR="$work/tmp" \
    TOP_APPS_PROFILE_FORCE_DATE=1 TOP_APPS_CPU_PROFILE_RUNS=1 TOP_APPS_CPU_PROFILE_WARMUPS=0 \
    "$BASH" --noprofile --norc -c 'unset EPOCHREALTIME; source "$TARGET_PATH"' \
    > "$work/profile-date.txt" 2> "$work/profile-date.err" \
    || fail 'Top Apps profiler did not run with forced GNU date fallback'
grep -Fq 'Clock: GNU date +%s%N fallback (forced; whole-call only)' "$work/profile-date.txt" \
    || fail 'Top Apps profiler did not report the forced GNU date fallback'
grep -Fq 'internal stage timings are omitted' "$work/profile-date.txt" \
    || fail 'forced date fallback did not disable internal timing'
grep -Fq 'Diagnostic clock launches (excluded above): 2.00 date per poll' "$work/profile-date.txt" \
    || fail 'forced date fallback should use exactly two date clock reads per poll'
grep -Eq 'top_apps_total_ms[[:space:]]+[0-9]' "$work/profile-date.txt" \
    || fail 'Top Apps profile did not produce whole-call timing with forced date fallback'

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
env -i PATH="$PATH" HOME="${HOME:-/tmp}" LC_ALL=C BENCH_CALL_LOG="$BENCH_CALL_LOG" \
    TARGET_PATH="$project/scripts/diagnostics/benchmark-system-monitor" \
    SYSTEM_MONITOR_BENCH_RUNS=1 SYSTEM_MONITOR_BENCH_WARMUPS=0 \
    "$BASH" --noprofile --norc -c 'unset EPOCHREALTIME; source "$TARGET_PATH"' \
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
# Test the collector's actual clock helper in an explicit Bash 5 process.
# Running the full process-table profiler here made this compatibility guard
# depend on unrelated host process/jq state and could fail before reaching the
# clock assertion. The helper itself is the exact fast path used by the profiler.
bash5="$(command -v bash)"
[[ -n "$bash5" && -x "$bash5" ]] || fail 'Bash executable for builtin-clock validation is missing'
clock_log="$work/profile-builtin.tsv"
clock_date_log="$work/profile-builtin-date.log"
mkdir -p "$work/builtin-bin"
cat > "$work/builtin-bin/date" <<'STUB'
#!/usr/bin/env bash
printf 'date was invoked\n' >> "$PROFILE_DATE_LOG"
exit 97
STUB
chmod +x "$work/builtin-bin/date"
env -i PATH="$work/builtin-bin:$PATH" HOME="${HOME:-/tmp}" LC_ALL=C \
    TARGET_PATH="$ROOT/scripts/system_monitor.d/top_apps.sh" \
    PROFILE_LOG="$clock_log" PROFILE_DATE_LOG="$clock_date_log" \
    TOP_APPS_PROFILE_WHOLE_CALL_ONLY=0 \
    "$bash5" --noprofile --norc -c '
        [[ "${BASH_VERSINFO[0]}" -ge 5 && "${EPOCHREALTIME:-}" =~ ^[0-9]+\.[0-9]+$ ]] || exit 42
        source "$TARGET_PATH"
        TOP_APPS_PROFILE_FILE="$PROFILE_LOG"
        TOP_APPS_PROFILE_RUN_ID=1
        stamp=""
        _top_apps_profile_clock stamp
        [[ "$stamp" =~ ^[0-9]+$ && "$stamp" -gt 0 ]]
        [[ ! -s "$PROFILE_LOG" ]]
        [[ ! -e "$PROFILE_DATE_LOG" ]]
    ' 2>"$work/profile-builtin.err" \
    || fail 'Top Apps collector clock helper failed in an isolated Bash 5 builtin-clock process'

printf 'Older-Bash date clock fallback, Bash builtin fast path, profile launch accounting and benchmark compatibility: OK\n'
