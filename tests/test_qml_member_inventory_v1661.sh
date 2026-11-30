#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

if find "$ROOT" -type f -name '*.py' -print -quit | grep -q .; then
  echo "Python source files are not allowed in the project tree" >&2
  exit 1
fi
REPORT="$(bash "$ROOT/scripts/audit_qml_member_inventory.sh")"

for expected in \
  'QML member syntax inventory — v1661 baseline' \
  'Mode: report-only, line-anchored; no tokenization, scope resolution, or duplicate detection' \
  'Files: 119 | Lines: 53946' \
  'property declarations: 2676' \
  'signal declarations: 61' \
  'function declarations: 1122' \
  'handler bindings: 849' \
  'id declarations: 1046' \
  'function declarations named onX: 168' \
  'Connections objects: 171' \
  'inline component declarations: 0' \
  'Raw identifier-colon lines: 19216 lines across 773 names' \
  'includes JavaScript/object-literal noise; not a QML binding count' \
  'No duplicate verdicts are produced by this inventory.'; do
  grep -Fq "$expected" <<<"$REPORT" || {
    printf 'QML member inventory output is missing expected marker: %s\n' "$expected" >&2
    exit 1
  }
done

SPEC="$ROOT/scripts/QML_MEMBER_GUARD_SPEC.md"
[[ -s "$SPEC" ]]
grep -Fq 'Connections function syntax' "$SPEC"
grep -Fq 'Grouped property blocks' "$SPEC"
grep -Fq 'JavaScript object keys like' "$SPEC"
grep -Fq 'No automatic fixes or source rewriting' "$SPEC"

printf '%s\n' "$REPORT"
printf 'QML member inventory v1661 specification and report-only contract: OK\n'
