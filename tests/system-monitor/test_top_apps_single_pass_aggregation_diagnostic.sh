#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SCRIPT="$ROOT/scripts/diagnostics/compare-top-apps-single-pass-aggregation"
fail() { printf 'Top Apps single-pass aggregation diagnostic: FAIL: %s\n' "$1" >&2; exit 1; }
help_output="$("$SCRIPT" --help)" || fail 'help invocation failed'
grep -Fq 'byte-for-byte' <<< "$help_output" || fail 'help omits output-equivalence guarantee'
if TOP_APPS_SINGLE_PASS_RUNS=0 "$SCRIPT" >/dev/null 2>&1; then fail 'zero measured pairs accepted'; fi
output="$(TOP_APPS_SINGLE_PASS_RUNS=2 TOP_APPS_SINGLE_PASS_WARMUPS=1 "$SCRIPT")" || fail 'short diagnostic run failed'
grep -Fq 'Output equivalence: byte-for-byte identical' <<< "$output" || fail 'diagnostic did not report equivalence'
grep -Eq '^legacy[[:space:]]+[0-9]+[.][0-9]+[[:space:]]+[0-9]+[.][0-9]+' <<< "$output" || fail 'current timing missing'
grep -Eq '^single_pass[[:space:]]+[0-9]+[.][0-9]+[[:space:]]+[0-9]+[.][0-9]+' <<< "$output" || fail 'single-pass timing missing'
grep -Fq 'Aggregation AWK launches per poll: legacy=1 | single_pass=1' <<< "$output" || fail 'AWK launch count missing'
printf 'Top Apps single-pass aggregation diagnostic contract: OK\n'
