#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TARGET="$ROOT/scripts/diagnostics/compare-network-connections-cache-publish"
fail() { printf 'System monitor single-file cache diagnostic: FAIL: %s\n' "$1" >&2; exit 1; }
[[ -x "$TARGET" ]] || fail 'cache comparison diagnostic is not executable'
"$TARGET" --help | grep -Fq 'NETWORK_CONNECTIONS_CACHE_COMPARE_RUNS' || fail 'help does not expose run-count control'
"$TARGET" --help | grep -Fq 'Captures one real nmcli snapshot' || fail 'help does not explain how the fixed snapshot is obtained'
if NETWORK_CONNECTIONS_CACHE_COMPARE_RUNS=0 "$TARGET" >/dev/null 2>&1; then
    fail 'zero measured pairs were accepted'
fi
printf 'System monitor single-file cache diagnostic CLI and input validation: OK\n'
