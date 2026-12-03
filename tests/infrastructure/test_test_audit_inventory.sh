#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
REPORT="$(bash "$ROOT/scripts/audit_tests.sh")"
grep -Fq 'Registration mismatches: missing=0, unregistered=0, registered-more-than-once=0' <<<"$REPORT"
grep -Fq 'Exact source duplicate groups: 0' <<<"$REPORT"
echo 'shell test inventory audit and exact duplicate guard: OK'
