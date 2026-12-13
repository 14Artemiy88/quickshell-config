#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SCRIPT="$ROOT/scripts/diagnostics/compare-top-apps-lazy-ide-cgroup"
fail() { printf 'Top Apps lazy IDE cgroup diagnostic: FAIL: %s\n' "$1" >&2; exit 1; }
help_output="$("$SCRIPT" --help)" || fail 'help invocation failed'
grep -Fq 'byte-identical' <<< "$help_output" || fail 'help omits output-equivalence guarantee'
if TOP_APPS_LAZY_IDE_RUNS=0 "$SCRIPT" >/dev/null 2>&1; then fail 'zero measured pairs accepted'; fi
output="$(TOP_APPS_LAZY_IDE_RUNS=2 TOP_APPS_LAZY_IDE_WARMUPS=1 "$SCRIPT")" || fail 'short diagnostic run failed'
grep -Fq 'Output equivalence: byte-for-byte identical' <<< "$output" || fail 'diagnostic did not report equivalence'
grep -Eq '^precomputed[[:space:]]+[0-9]+[.][0-9]+[[:space:]]+[0-9]+[.][0-9]+' <<< "$output" || fail 'precomputed timing missing'
grep -Eq '^lazy_cgroup[[:space:]]+[0-9]+[.][0-9]+[[:space:]]+[0-9]+[.][0-9]+' <<< "$output" || fail 'lazy timing missing'
grep -Fq 'Aggregation AWK launches per poll: precomputed=1 | lazy_cgroup=1' <<< "$output" || fail 'AWK launch count missing'
printf 'Top Apps lazy IDE cgroup diagnostic contract: OK\n'
