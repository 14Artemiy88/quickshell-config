#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TARGET="$ROOT/scripts/diagnostics/compare-top-apps-direct-json"
fail() { printf 'Top Apps direct JSON diagnostic: FAIL: %s\n' "$*" >&2; exit 1; }
help_output="$("$TARGET" --help)" || fail 'help invocation failed'
grep -Fq 'production-default' <<< "$help_output" || fail 'help omits production-default direct JSON description'
grep -Fq 'TOP_APPS_DIRECT_JSON=0' <<< "$help_output" || fail 'help omits legacy rollback control'
if TOP_APPS_DIRECT_JSON_COMPARE_RUNS=0 "$TARGET" >/dev/null 2>&1; then fail 'zero measured pairs accepted'; fi
output="$(TOP_APPS_DIRECT_JSON_COMPARE_RUNS=2 TOP_APPS_DIRECT_JSON_COMPARE_WARMUPS=1 "$TARGET")" || fail 'short diagnostic run failed'
grep -Fq 'Output equivalence: byte-for-byte identical' <<< "$output" || fail 'diagnostic did not report byte identity'
grep -Eq '^legacy[[:space:]]+[0-9]+[.][0-9]+[[:space:]]+[0-9]+[.][0-9]+' <<< "$output" || fail 'legacy timing missing'
grep -Eq '^direct[[:space:]]+[0-9]+[.][0-9]+[[:space:]]+[0-9]+[.][0-9]+' <<< "$output" || fail 'direct timing missing'
grep -Fq 'legacy=1 AWK + 1 jq | direct=1 AWK' <<< "$output" || fail 'launch count missing'
grep -Fq 'Production default: direct AWK JSON | rollback: TOP_APPS_DIRECT_JSON=0' <<< "$output" || fail 'production default/rollback note missing'
printf 'Top Apps direct JSON diagnostic contract: OK\n'
