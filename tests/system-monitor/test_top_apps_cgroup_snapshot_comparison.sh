#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TARGET="$ROOT/scripts/diagnostics/compare-top-apps-cpu-cgroup-scan"
fail() { printf 'Top Apps cgroup snapshot comparison: FAIL: %s\n' "$1" >&2; exit 1; }

[[ -x "$TARGET" ]] || fail 'comparison diagnostic is missing or not executable'
"$TARGET" --help | grep -Fq 'TOP_APPS_CGROUP_SCAN_RUNS' || fail 'help does not expose run-count controls'
if TOP_APPS_CGROUP_SCAN_RUNS=0 TOP_APPS_CGROUP_SCAN_WARMUPS=0 "$TARGET" >/dev/null 2>&1; then
    fail 'zero measured pairs were accepted'
fi

work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir -m 700 "$work/tmp"
TMPDIR="$work/tmp" TOP_APPS_PROFILE_FORCE_UPTIME=1 \
    TOP_APPS_CGROUP_SCAN_RUNS=1 TOP_APPS_CGROUP_SCAN_WARMUPS=0 \
    "$TARGET" > "$work/report.txt" 2> "$work/stderr.txt" \
    || fail 'paired snapshot diagnostic failed on the current process table'

for expected in \
    'with_cgroup_ps / ps_ms' \
    'with_cgroup_ps / awk_scan_ms' \
    'with_cgroup_ps / complete_snapshot_ms' \
    'procfs_cgroup / complete_snapshot_ms' \
    'cgroup file reads:' \
    'Paired procfs-minus-ps complete_snapshot_ms:'; do
    grep -Fq "$expected" "$work/report.txt" || fail "report is missing $expected"
done
[[ -z "$(find "$work/tmp" -mindepth 1 -maxdepth 1 -print -quit)" ]] \
    || fail 'diagnostic left its temporary directory behind'

echo 'Top Apps paired cgroup snapshot diagnostic, stage reporting and cleanup: OK'
