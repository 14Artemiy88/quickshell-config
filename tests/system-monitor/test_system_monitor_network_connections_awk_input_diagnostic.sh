#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TARGET="$ROOT/scripts/diagnostics/compare-network-connections-awk-input"
AWK_SOURCE="$ROOT/scripts/system_monitor.d/network_connections_json.awk"
fail() { printf 'System monitor Networks AWK input diagnostic: FAIL: %s\n' "$1" >&2; exit 1; }
[[ -x "$TARGET" ]] || fail 'AWK input comparison diagnostic is not executable'
[[ -s "$AWK_SOURCE" ]] || fail 'shared Networks AWK encoder source is missing'
"$TARGET" --help | grep -Fq 'NETWORK_CONNECTIONS_AWK_INPUT_COMPARE_RUNS' || fail 'help omits run-count control'
"$TARGET" --help | grep -Fq 'byte-identical' || fail 'help omits output identity contract'
if NETWORK_CONNECTIONS_AWK_INPUT_COMPARE_RUNS=0 "$TARGET" >/dev/null 2>&1; then
    fail 'zero measured pairs were accepted'
fi
"$TARGET" --help | grep -Fq 'stream path uses pipefail' || fail 'help omits stream failure contract'
printf 'System monitor Networks AWK input diagnostic CLI and source contract: OK\n'
