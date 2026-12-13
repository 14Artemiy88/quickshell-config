#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TARGET="$ROOT/scripts/diagnostics/profile-top-apps-combined"
fail() { printf 'Top Apps combined profiling: FAIL: %s\n' "$1" >&2; exit 1; }

[[ -x "$TARGET" ]] || fail 'combined profiler is missing or not executable'
"$TARGET" --help | grep -Fq 'TOP_APPS_COMBINED_PROFILE_RUNS' || fail 'help does not expose run-count controls'
"$TARGET" --help | grep -Fq 'actual combined Top Apps CPU+RAM collector' || fail 'help does not explain combined production coverage'

work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir -m 700 "$work/tmp"
TMPDIR="$work/tmp" TOP_APPS_PROFILE_FORCE_UPTIME=1 \
TOP_APPS_COMBINED_PROFILE_RUNS=2 TOP_APPS_COMBINED_PROFILE_WARMUPS=1 \
    "$TARGET" > "$work/direct.txt" 2> "$work/direct.err" \
    || fail 'profiler failed on the current process table'

grep -Fq 'JSON path: direct AWK JSON (production default)' "$work/direct.txt" \
    || fail 'default combined profile did not select direct JSON'
for metric in proc_scan_awk_ms snapshot_total_ms total_memory_read_ms combined_json_awk_ms top_apps_total_ms; do
    grep -Eq "^[[:space:]]*$metric[[:space:]]+[0-9]" "$work/direct.txt" \
        || fail "direct profile is missing $metric"
done
for metric in process_rows proc_stat_reads cmdline_reads cgroup_lookups; do
    grep -Fq "$metric" "$work/direct.txt" || fail "direct profile is missing $metric counts"
done
grep -Fq 'System pressure (start):' "$work/direct.txt" || fail 'start pressure context is missing'
grep -Fq 'System pressure (end):' "$work/direct.txt" || fail 'end pressure context is missing'
grep -Fq 'External command launches:' "$work/direct.txt" || fail 'external command count is missing'
grep -Fq 'awk' "$work/direct.txt" || fail 'AWK launch count is missing'
! grep -Eq '^[[:space:]]+jq[[:space:]]+[0-9]' "$work/direct.txt" \
    || fail 'direct JSON collector unexpectedly launched jq'
[[ -z "$(find "$work/tmp" -mindepth 1 -maxdepth 1 -print -quit)" ]] \
    || fail 'direct profiler left temporary files behind'

# Explicit rollback must profile the old TSV/Bash/jq compatibility branch.
TMPDIR="$work/tmp" TOP_APPS_PROFILE_FORCE_UPTIME=1 TOP_APPS_DIRECT_JSON=0 \
TOP_APPS_COMBINED_PROFILE_RUNS=2 TOP_APPS_COMBINED_PROFILE_WARMUPS=1 \
    "$TARGET" > "$work/legacy.txt" 2> "$work/legacy.err" \
    || fail 'legacy combined rollback profile failed'
grep -Fq 'JSON path: legacy TSV/Bash/jq compatibility path' "$work/legacy.txt" \
    || fail 'explicit direct-JSON rollback was not honored'
for metric in combined_aggregate_awk_ms json_jq_ms; do
    grep -Eq "^[[:space:]]*$metric[[:space:]]+[0-9]" "$work/legacy.txt" \
        || fail "legacy profile is missing $metric"
done
grep -Eq '^[[:space:]]+jq[[:space:]]+[0-9]' "$work/legacy.txt" \
    || fail 'legacy path did not report its jq launch'

if TOP_APPS_COMBINED_PROFILE_RUNS=0 TOP_APPS_COMBINED_PROFILE_WARMUPS=0 "$TARGET" >/dev/null 2>&1; then
    fail 'zero measured runs were accepted'
fi
if TOP_APPS_COMBINED_PROFILE_RUNS=1 TOP_APPS_COMBINED_PROFILE_WARMUPS=0 \
    TOP_APPS_COMBINED_PROFILE_REMAINDER=2 "$TARGET" >/dev/null 2>&1; then
    fail 'invalid system-remainder flag was accepted'
fi

printf 'Top Apps combined CPU/RAM production-path profile, stage timings, direct JSON/legacy modes and state cleanup: OK\n'
