#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TARGET="$ROOT/scripts/diagnostics/compare-top-apps-cpu-inventory"
fail() { printf 'Top Apps CPU inventory comparison: FAIL: %s\n' "$1" >&2; exit 1; }

[[ -x "$TARGET" ]] || fail 'paired inventory diagnostic is missing or not executable'
"$TARGET" --help | grep -Fq 'TOP_APPS_CPU_INVENTORY_RUNS' || fail 'help omits run-count control'
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir -m 700 "$work/tmp"
TMPDIR="$work/tmp" TOP_APPS_CPU_INVENTORY_RUNS=2 TOP_APPS_CPU_INVENTORY_WARMUPS=1 \
    "$TARGET" > "$work/report.txt" 2> "$work/stderr.txt" \
    || fail 'paired inventory diagnostic failed'
for label in 'ps_inventory' 'procfs_inventory' 'procfs-minus-ps' 'External command launches'; do
    grep -Fq "$label" "$work/report.txt" || fail "report is missing $label"
done
! grep -Fq 'Clock: Bash EPOCHREALTIME' "$work/report.txt" || fail 'diagnostic should use its explicit date boundary clock'
grep -Fq 'date boundaries per poll add similar jitter' "$work/report.txt" || fail 'timing caveat is missing'
grep -Eq '^  procfs 5[.]00$' "$work/report.txt" || fail 'procfs path did not omit the ps command launch'
grep -Eq '^  ps +6[.]00$' "$work/report.txt" || fail 'ps fallback command launch count changed'
[[ -z "$(find "$work/tmp" -mindepth 1 -maxdepth 1 -print -quit)" ]] || fail 'diagnostic leaked temporary state'
if TOP_APPS_CPU_INVENTORY_RUNS=0 TOP_APPS_CPU_INVENTORY_WARMUPS=0 "$TARGET" >/dev/null 2>&1; then
    fail 'zero measured pairs were accepted'
fi
echo 'Top Apps CPU procfs-vs-ps inventory A/B diagnostic: OK'
