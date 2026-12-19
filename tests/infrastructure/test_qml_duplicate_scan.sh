#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SCANNER="$ROOT/scripts/diagnostics/qml-duplicate-scan"
FIXTURES="$ROOT/tests/fixtures/qml-member-corpus"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
[[ -x "$SCANNER" ]] || fail 'qml-duplicate-scan is not executable'
"$SCANNER" --help >/dev/null
mkdir -p "$TMP/project/components"
cp "$FIXTURES/same-scope-duplicates.qml" "$TMP/project/components/duplicates.qml"
cp "$FIXTURES/separate-scopes.qml" "$TMP/project/components/separate.qml"
cp "$FIXTURES/javascript-shadowing.qml" "$TMP/project/components/javascript.qml"

"$SCANNER" "$TMP/project" >"$TMP/report.tsv"
"$SCANNER" "$TMP/project" >"$TMP/repeat.tsv"
cmp -s "$TMP/report.tsv" "$TMP/repeat.tsv" || fail 'duplicate candidate report is not deterministic'
qsw_assert_contains "$TMP/report.tsv" '# qml-duplicate-scan-tsv-v1; candidates only, not confirmed QML errors' 'report explicitly distinguishes candidates from confirmed errors'
qsw_assert_contains "$TMP/report.tsv" '# files_scanned=3 ' 'scanner reports production file count'
qsw_assert_contains "$TMP/report.tsv" $'CANDIDATE\t./components/duplicates.qml' 'candidate rows contain stable relative paths'
qsw_assert_contains "$TMP/report.tsv" $'\tduplicateProperty\t2\tPROPERTY\tint' 'same-scope property duplicates are grouped'
qsw_assert_contains "$TMP/report.tsv" $'\tduplicateSignal\t2\tSIGNAL' 'same-scope signal duplicates are grouped'
qsw_assert_contains "$TMP/report.tsv" $'\tduplicateFunction\t2\tFUNCTION' 'same-scope function duplicates are grouped'
qsw_assert_contains "$TMP/report.tsv" $'\tonDuplicateChanged\t2\tHANDLER' 'legacy/function handler forms are grouped together'
qsw_assert_contains "$TMP/report.tsv" $'\tcrossKind\t2\tPROPERTY' 'cross-kind same-name declaration remains a candidate'
qsw_assert_not_contains "$TMP/report.tsv" 'sharedName' 'same names in independent scopes are not grouped'
qsw_assert_not_contains "$TMP/report.tsv" 'fakeSignal' 'JavaScript lookalikes are not reported'
qsw_assert_not_contains "$TMP/report.tsv" 'onSyntheticChanged' 'JavaScript object fields are not reported as handlers'
qsw_assert_contains "$TMP/report.tsv" 'duplicate_groups=5' 'candidate group count is summarized'

# The scanner excludes tests/ and fixtures when scanning a real project tree.
mkdir -p "$TMP/project/tests/fixtures"
cp "$FIXTURES/same-scope-duplicates.qml" "$TMP/project/tests/fixtures/ignored.qml"
"$SCANNER" "$TMP/project" >"$TMP/with-tests.tsv"
qsw_assert_contains "$TMP/with-tests.tsv" '# files_scanned=3 ' 'test QML files are excluded from production inventory'
qsw_assert_not_contains "$TMP/with-tests.tsv" './tests/' 'test paths never enter candidate output'

if "$SCANNER" "$TMP/missing-root" >"$TMP/invalid.out" 2>"$TMP/invalid.err"; then
    fail 'nonexistent project root unexpectedly succeeded'
else
    status=$?
fi
[[ "$status" == 2 ]] || fail "invalid project root returned $status instead of 2"

# A malformed source must abort the scan instead of publishing a partial report.
cp "$ROOT/tests/fixtures/qml-scope-walker/unclosed-scope.qml" "$TMP/project/components/broken.qml"
if "$SCANNER" "$TMP/project" >"$TMP/malformed.out" 2>"$TMP/malformed.err"; then
    fail 'scan with malformed production QML unexpectedly succeeded'
else
    status=$?
fi
[[ "$status" == 2 ]] || fail "malformed source returned $status instead of 2"
qsw_assert_contains "$TMP/malformed.err" 'failed to collect declarations' 'malformed input is surfaced and fails the full scan'

printf 'QML duplicate scan: same-scope grouping, scope isolation, JS exclusion, stable report and production path filtering: OK\n'
