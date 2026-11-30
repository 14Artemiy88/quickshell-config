#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET="$ROOT/scripts/diagnostics/profile-top-apps-cpu"
fail() { printf 'Top Apps CPU profiling v1643: FAIL: %s\n' "$1" >&2; exit 1; }

[[ -x "$TARGET" ]] || fail 'profiler is missing or not executable'
"$TARGET" --help | grep -Fq 'TOP_APPS_CPU_PROFILE_RUNS' || fail 'help does not expose run-count controls'

work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir -m 700 "$work/tmp"
TMPDIR="$work/tmp" TOP_APPS_CPU_PROFILE_RUNS=2 TOP_APPS_CPU_PROFILE_WARMUPS=1 \
    "$TARGET" > "$work/report.txt" 2> "$work/stderr.txt" \
    || fail 'profiler failed on the current process table'

if grep -Fq 'Clock: GNU date +%s%N fallback' "$work/report.txt"; then
    grep -Eq '^[[:space:]]*top_apps_total_ms[[:space:]]+[0-9]' "$work/report.txt" \
        || fail 'whole-call timing is missing with the fallback clock'
    ! grep -Eq '^[[:space:]]*(ps|proc_walk|snapshot_awk|snapshot_total|aggregate_awk|remainder_awk|format_awk|json_jq)_ms[[:space:]]' "$work/report.txt" \
        || fail 'fallback clock unexpectedly emitted distorted internal stage timings'
else
    for metric in ps_ms proc_walk_ms snapshot_awk_ms snapshot_total_ms aggregate_awk_ms \
        remainder_awk_ms format_awk_ms json_jq_ms top_apps_total_ms; do
        grep -Eq "^[[:space:]]*$metric[[:space:]]+[0-9]" "$work/report.txt" \
            || fail "profile report is missing $metric"
    done
fi
for metric in process_rows proc_stat_reads cmdline_reads; do
    grep -Fq "$metric" "$work/report.txt" || fail "profile report is missing $metric counts"
done
grep -Fq 'External command launches:' "$work/report.txt" || fail 'external command invocation count is missing'
for command in ps awk jq flock mktemp mv rm; do
    grep -Eq "^[[:space:]]+$command[[:space:]]+[0-9]" "$work/report.txt" \
        || fail "external invocation breakdown is missing $command"
done
[[ -z "$(find "$work/tmp" -mindepth 1 -maxdepth 1 -print -quit)" ]] \
    || fail 'profiler left temporary state behind'

if TOP_APPS_CPU_PROFILE_RUNS=0 TOP_APPS_CPU_PROFILE_WARMUPS=0 "$TARGET" >/dev/null 2>&1; then
    fail 'zero measured runs were accepted'
fi
if TOP_APPS_CPU_PROFILE_RUNS=1 TOP_APPS_CPU_PROFILE_WARMUPS=0 TOP_APPS_CPU_PROFILE_REMAINDER=2 \
    "$TARGET" >/dev/null 2>&1; then
    fail 'invalid remainder flag was accepted'
fi

# The hooks must be disabled during ordinary polling unless the opt-in profile
# file and run ID are both set by the standalone diagnostic.
grep -Fq 'TOP_APPS_PROFILE_FILE' "$ROOT/scripts/system_monitor.d/top_apps.sh" \
    || fail 'collector does not expose the opt-in profile gate'

echo 'Top Apps CPU stage timings, /proc scan counts, external launch inventory and state cleanup: OK'
