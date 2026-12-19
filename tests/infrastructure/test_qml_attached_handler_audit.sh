#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
AUDIT="$ROOT/scripts/diagnostics/qml-attached-handler-audit"
FIXTURE="$ROOT/tests/fixtures/qml-member-corpus/attached-handlers.qml"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

[[ -x "$AUDIT" ]] || fail 'attached handler audit is not executable'
"$AUDIT" --help >/dev/null
"$ROOT/scripts/diagnostics/qml-scope-walker" "$FIXTURE" \
    | LC_ALL=C awk -v input_file="$FIXTURE" -f "$ROOT/scripts/diagnostics/qml-attached-handler-audit.awk" >"$TMP/fixture.tsv"
"$ROOT/scripts/diagnostics/qml-scope-walker" "$FIXTURE" \
    | LC_ALL=C awk -v input_file="$FIXTURE" -f "$ROOT/scripts/diagnostics/qml-attached-handler-audit.awk" >"$TMP/repeat.tsv"
cmp -s "$TMP/fixture.tsv" "$TMP/repeat.tsv" || fail 'attached handler audit is not deterministic'
qsw_assert_contains "$TMP/fixture.tsv" $'ATTACHED_HANDLER\t' 'attached handler records are emitted'
[[ "$(awk -F '\t' '$1 == "ATTACHED_HANDLER" && $5 == "Component.onCompleted" { n++ } END { print n + 0 }' "$TMP/fixture.tsv")" == 3 ]] \
    || fail 'root duplicate and child Component.onCompleted handlers should all be preserved'
awk -F '\t' '$1 == "ATTACHED_HANDLER" && $5 == "Component.onCompleted" { key = $2 SUBSEP $3 SUBSEP $5; groups[key]++; if (groups[key] > 1) duplicate = 1 } END { for (key in groups) { n++; if (groups[key] == 2) has_pair = 1; if (groups[key] == 1) has_child = 1 } if (n != 2 || !has_pair || !has_child) exit 1 }' \
    "$TMP/fixture.tsv" || fail 'same-scope attached handlers group together while child scope remains isolated'
[[ "$(awk -F '\t' '$1 == "ATTACHED_HANDLER" && $5 == "Accessible.onPressAction" { n++ } END { print n + 0 }' "$TMP/fixture.tsv")" == 2 ]] \
    || fail 'Accessible handler paths should be retained independently'
[[ "$(awk -F '\t' '$1 == "ATTACHED_HANDLER" && $5 == "Keys.onPressed" { n++ } END { print n + 0 }' "$TMP/fixture.tsv")" == 1 ]] \
    || fail 'Keys handler should be retained'
qsw_assert_not_contains "$TMP/fixture.tsv" 'onFakeChanged' 'JavaScript object lookalikes are excluded'


# The main member collector now owns these declarations. Its records must
# agree with the independent audit on every qualified path and source location.
"$ROOT/scripts/diagnostics/qml-member-collector" "$FIXTURE" >"$TMP/members.tsv"
awk -F '\t' '$1 == "MEMBER" && $5 == "ATTACHED_HANDLER" { print $2 "\t" $3 "\t" $4 "\t" $6 "\t" $9 }' "$TMP/members.tsv" \
    | LC_ALL=C sort >"$TMP/member-attached.tsv"
awk -F '\t' '$1 == "ATTACHED_HANDLER" { print $2 "\t" $3 "\t" $4 "\t" $5 "\t" $7 }' "$TMP/fixture.tsv" \
    | LC_ALL=C sort >"$TMP/audit-attached.tsv"
cmp -s "$TMP/member-attached.tsv" "$TMP/audit-attached.tsv" || fail 'main member collector and independent attached-handler audit disagree on path/scope/source line'

# The production duplicate scanner must now report the intentional duplicate
# Component.onCompleted pair, while keeping the child object's handler separate.
mkdir -p "$TMP/project/components"
cp "$FIXTURE" "$TMP/project/components/attached.qml"
"$ROOT/scripts/diagnostics/qml-duplicate-scan" "$TMP/project" >"$TMP/duplicates.tsv"
qsw_assert_contains "$TMP/duplicates.tsv" $'\tComponent.onCompleted\t2\tATTACHED_HANDLER' 'attached duplicate pair reaches the common duplicate scanner'
qsw_assert_not_contains "$TMP/duplicates.tsv" $'\tAccessible.onPressAction\t2\tATTACHED_HANDLER' 'same attached path in a child scope is not grouped with the parent'

if command -v busybox >/dev/null 2>&1 && busybox awk 'BEGIN { exit 0 }' >/dev/null 2>&1; then
    "$ROOT/scripts/diagnostics/qml-scope-walker" "$FIXTURE" >"$TMP/walker.tsv"
    LC_ALL=C busybox awk -v input_file="$FIXTURE" -f "$ROOT/scripts/diagnostics/qml-attached-handler-audit.awk" "$TMP/walker.tsv" >"$TMP/busybox.tsv"
    cmp -s "$TMP/fixture.tsv" "$TMP/busybox.tsv" || fail 'BusyBox AWK output differs from system AWK'
fi

printf 'QML attached-handler audit: qualified paths, QML scope isolation and JavaScript exclusion: OK\n'
