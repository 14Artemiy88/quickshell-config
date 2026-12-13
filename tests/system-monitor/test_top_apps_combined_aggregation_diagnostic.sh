#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SCRIPT="$ROOT/scripts/diagnostics/compare-top-apps-combined-aggregation"
fail() { printf 'Top Apps combined aggregation diagnostic: FAIL: %s\n' "$1" >&2; exit 1; }

help_output="$("$SCRIPT" --help)" || fail 'help invocation failed'
grep -Fq 'fixed input' <<< "${help_output,,}" || fail 'help does not explain fixed-snapshot comparison'

if TOP_APPS_COMBINED_AGGREGATION_RUNS=0 "$SCRIPT" >/dev/null 2>&1; then
    fail 'zero measured pairs were accepted'
fi

output="$(TOP_APPS_COMBINED_AGGREGATION_RUNS=2 TOP_APPS_COMBINED_AGGREGATION_WARMUPS=1 "$SCRIPT")" \
    || fail 'short diagnostic run failed'
grep -Fq 'Variants: separate CPU AWK + RAM AWK vs. one combined CPU/RAM AWK' <<< "$output" \
    || fail "variant description missing: $output"
grep -Eq '^separate[[:space:]]+[0-9]+[.][0-9]+[[:space:]]+[0-9]+[.][0-9]+$' <<< "$output" \
    || fail "separate timing row missing: $output"
grep -Eq '^combined[[:space:]]+[0-9]+[.][0-9]+[[:space:]]+[0-9]+[.][0-9]+$' <<< "$output" \
    || fail "combined timing row missing: $output"
grep -Fq 'Aggregation AWK launches per poll: separate=2 | combined=1' <<< "$output" \
    || fail "AWK launch comparison missing: $output"

printf 'Top Apps combined aggregation diagnostic input validation and output contract: OK\n'
