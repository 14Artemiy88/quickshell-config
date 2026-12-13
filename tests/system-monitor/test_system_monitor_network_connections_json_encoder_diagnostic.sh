#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TARGET="$ROOT/scripts/diagnostics/compare-network-connections-json-encoder"
fail() { printf 'System monitor Networks JSON encoder diagnostic: FAIL: %s\n' "$1" >&2; exit 1; }
[[ -x "$TARGET" ]] || fail 'JSON encoder comparison diagnostic is not executable'
"$TARGET" --help | grep -Fq 'NETWORK_CONNECTIONS_JSON_COMPARE_RUNS' || fail 'help omits run-count control'
"$TARGET" --help | grep -Fq 'byte-for-byte' || fail 'help omits byte identity contract'
if NETWORK_CONNECTIONS_JSON_COMPARE_RUNS=0 "$TARGET" >/dev/null 2>&1; then
    fail 'zero measured pairs were accepted'
fi
printf 'System monitor Networks JSON encoder diagnostic CLI and input validation: OK\n'
