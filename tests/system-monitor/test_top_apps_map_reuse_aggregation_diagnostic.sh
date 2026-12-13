#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SCRIPT="$ROOT/scripts/diagnostics/compare-top-apps-map-reuse-aggregation"
fail() { printf 'Top Apps map-reuse diagnostic: FAIL: %s\n' "$1" >&2; exit 1; }
help_output="$("$SCRIPT" --help)" || fail 'help invocation failed'
grep -Fq 'byte-for-byte output equivalence' <<< "$help_output" || fail 'help omits the equivalence guarantee'
if TOP_APPS_MAP_REUSE_RUNS=0 "$SCRIPT" >/dev/null 2>&1; then fail 'zero measured pairs accepted'; fi
output="$(TOP_APPS_MAP_REUSE_RUNS=2 TOP_APPS_MAP_REUSE_WARMUPS=1 "$SCRIPT")" || fail 'short diagnostic run failed'
grep -Fq 'Output equivalence: byte-for-byte identical' <<< "$output" || fail 'diagnostic did not report equivalence'
grep -Eq '^current[[:space:]]+[0-9]+[.][0-9]+[[:space:]]+[0-9]+[.][0-9]+' <<< "$output" || fail 'current timing missing'
grep -Eq '^reuse_maps[[:space:]]+[0-9]+[.][0-9]+[[:space:]]+[0-9]+[.][0-9]+' <<< "$output" || fail 'candidate timing missing'
grep -Fq 'Aggregation AWK launches per poll: current=1 | reuse_maps=1' <<< "$output" || fail 'AWK launch count missing'
printf 'Top Apps map-reuse diagnostic contract: OK\n'
