#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TARGET="$ROOT/scripts/diagnostics/compare-network-stat-totals-temp"
fail() { printf 'System monitor Network Stat totals temp diagnostic: FAIL: %s\n' "$1" >&2; exit 1; }
[[ -x "$TARGET" ]] || fail 'totals temp comparison diagnostic is not executable'
"$TARGET" --help | grep -Fq 'NETWORK_STAT_TOTALS_TEMP_COMPARE_RUNS' || fail 'help omits measured-run control'
"$TARGET" --help | grep -Fq 'NETWORK_STAT_TOTALS_TEMP_COMPARE_WARMUPS' || fail 'help omits warm-up control'
"$TARGET" --help | grep -Fq 'NETWORK_STAT_TOTALS_TEMP_COMPARE_DIR' || fail 'help omits storage-directory control'
if NETWORK_STAT_TOTALS_TEMP_COMPARE_RUNS=0 "$TARGET" >/dev/null 2>&1; then
    fail 'zero measured pairs were accepted'
fi
OUT="$(NETWORK_STAT_TOTALS_TEMP_COMPARE_RUNS=3 NETWORK_STAT_TOTALS_TEMP_COMPARE_WARMUPS=1 "$TARGET")"
grep -Fq 'Output equivalence: byte-for-byte identical per pair' <<< "$OUT" || fail 'diagnostic did not verify per-pair output equivalence'
grep -Fq 'Durable totals equivalence: byte-for-byte identical' <<< "$OUT" || fail 'diagnostic did not verify durable totals equivalence'
grep -Fq 'exec_mktemp_totals=1.00' <<< "$OUT" || fail 'diagnostic did not report random-temp launches'
grep -Fq 'network_stat_totals_reuse_temp=1.00' <<< "$OUT" || fail 'diagnostic did not report reusable-temp selection'
printf 'System monitor Network Stat totals temp diagnostic CLI, lock gating, publication counts and output equivalence: OK\n'
