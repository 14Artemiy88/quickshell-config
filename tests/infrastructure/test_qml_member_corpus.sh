#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
COLLECTOR="$ROOT/scripts/diagnostics/qml-member-collector"
FIXTURES="$ROOT/tests/fixtures/qml-member-corpus"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
[[ -x "$COLLECTOR" ]] || fail 'qml-member-collector is not executable'

# Intentional same-object duplicates must all survive collection. The next
# detector stage will classify these by the pair (scope ID, member name).
"$COLLECTOR" "$FIXTURES/same-scope-duplicates.qml" >"$TMP/duplicates.tsv"
qsw_assert_contains "$TMP/duplicates.tsv" $'PROPERTY\tduplicateProperty\tint' 'first duplicate property is retained'
qsw_assert_contains "$TMP/duplicates.tsv" $'PROPERTY\tduplicateProperty\tstring' 'second duplicate property is retained'
[[ "$(awk -F '\t' '$1 == "MEMBER" && $5 == "PROPERTY" && $6 == "duplicateProperty" { n++ } END { print n + 0 }' "$TMP/duplicates.tsv")" == 2 ]] \
    || fail 'duplicate property pair was not collected twice'
qsw_assert_contains "$TMP/duplicates.tsv" $'SIGNAL\tduplicateSignal' 'first duplicate signal is retained'
[[ "$(awk -F '\t' '$1 == "MEMBER" && $5 == "SIGNAL" && $6 == "duplicateSignal" { n++ } END { print n + 0 }' "$TMP/duplicates.tsv")" == 2 ]] \
    || fail 'duplicate signal pair was not collected twice'
[[ "$(awk -F '\t' '$1 == "MEMBER" && $5 == "FUNCTION" && $6 == "duplicateFunction" { n++ } END { print n + 0 }' "$TMP/duplicates.tsv")" == 2 ]] \
    || fail 'duplicate function pair was not collected twice'
[[ "$(awk -F '\t' '$1 == "MEMBER" && $5 == "HANDLER" && $6 == "onDuplicateChanged" { n++ } END { print n + 0 }' "$TMP/duplicates.tsv")" == 2 ]] \
    || fail 'legacy and function-form duplicate handler pair was not collected twice'
[[ "$(awk -F '\t' '$1 == "MEMBER" && $6 == "crossKind" { n++ } END { print n + 0 }' "$TMP/duplicates.tsv")" == 2 ]] \
    || fail 'same-name property/function cross-kind pair was not retained'

# The same names in independent QML scopes are valid and must not be grouped
# as duplicates by a later detector.
"$COLLECTOR" "$FIXTURES/separate-scopes.qml" >"$TMP/scopes.tsv"
property_count="$(awk -F '\t' '$1 == "MEMBER" && $5 == "PROPERTY" && $6 == "sharedName" { n++ } END { print n + 0 }' "$TMP/scopes.tsv")"
function_count="$(awk -F '\t' '$1 == "MEMBER" && $5 == "FUNCTION" && $6 == "refresh" { n++ } END { print n + 0 }' "$TMP/scopes.tsv")"
signal_count="$(awk -F '\t' '$1 == "MEMBER" && $5 == "SIGNAL" && $6 == "activated" { n++ } END { print n + 0 }' "$TMP/scopes.tsv")"
[[ "$property_count" == 6 ]] || fail "sharedName property expected in six independent scopes, got $property_count"
[[ "$function_count" == 6 ]] || fail "refresh function expected in six independent scopes, got $function_count"
[[ "$signal_count" == 5 ]] || fail "activated signal expected in five independent scopes, got $signal_count"
scope_count="$(awk -F '\t' '$1 == "MEMBER" && $6 == "sharedName" { seen[$3] = 1 } END { for (s in seen) n++; print n + 0 }' "$TMP/scopes.tsv")"
[[ "$scope_count" == 6 ]] || fail "sharedName should belong to six distinct scopes, got $scope_count"

# Declarations-looking tokens inside JS functions, closures, object literals,
# strings, regexes, comments and QML group-property blocks are not QML members.
"$COLLECTOR" "$FIXTURES/javascript-shadowing.qml" >"$TMP/shadowing.tsv"
qsw_assert_contains "$TMP/shadowing.tsv" $'PROPERTY\tvalues\tvar' 'real outer property is collected'
qsw_assert_contains "$TMP/shadowing.tsv" $'FUNCTION\tevaluate' 'real outer function is collected'
qsw_assert_contains "$TMP/shadowing.tsv" $'PROPERTY\tcallback\tvar' 'function-valued property is collected'
qsw_assert_contains "$TMP/shadowing.tsv" $'PROPERTY\tliterals\tstring' 'real property after comments and JS is collected'
for fake in fakeComment fakeSignal fakeFunction onSyntheticChanged onNestedChanged onReadyChanged onFakeChanged; do
    qsw_assert_not_contains "$TMP/shadowing.tsv" "$fake" "JS/comment/string token $fake is not emitted as a QML member"
done
[[ "$(awk -F '\t' '$1 == "MEMBER" { n++ } END { print n + 0 }' "$TMP/shadowing.tsv")" == 4 ]] \
    || fail 'JavaScript shadowing fixture emitted unexpected QML members'

# Declaration form fixture gives a compact compatibility matrix independent
# from the original broad member-collector fixture.
"$COLLECTOR" "$FIXTURES/declaration-forms.qml" >"$TMP/forms.tsv"
qsw_assert_contains "$TMP/forms.tsv" $'PROPERTY\tcontent\tlist<Item>\tdefault' 'default generic property is retained'
qsw_assert_contains "$TMP/forms.tsv" $'PROPERTY\tselected\talias\trequired' 'required alias is retained'
qsw_assert_contains "$TMP/forms.tsv" $'PROPERTY\tcontroller\tQtObject\treadonly,required' 'combined modifiers are retained'
qsw_assert_contains "$TMP/forms.tsv" $'FUNCTION\tformat\tstring' 'return-annotated function is retained'
qsw_assert_contains "$TMP/forms.tsv" $'HANDLER\tonVisibleChanged\tfunction' 'function-form handler is normalized'

# Both AWK implementations must emit exactly the same records where BusyBox
# AWK is available; the fixtures are small but exercise all collector paths.
if command -v busybox >/dev/null 2>&1 && busybox awk 'BEGIN { exit 0 }' >/dev/null 2>&1; then
    for fixture in same-scope-duplicates.qml separate-scopes.qml javascript-shadowing.qml declaration-forms.qml; do
        "$ROOT/scripts/diagnostics/qml-scope-walker" "$FIXTURES/$fixture" >"$TMP/walker.tsv"
        LC_ALL=C busybox awk -v input_file="$FIXTURES/$fixture" -f "$ROOT/scripts/diagnostics/qml-member-collector.awk" "$TMP/walker.tsv" >"$TMP/busybox.tsv"
        "$COLLECTOR" "$FIXTURES/$fixture" >"$TMP/system.tsv"
        cmp -s "$TMP/system.tsv" "$TMP/busybox.tsv" || fail "BusyBox AWK output differs for $fixture"
    done
fi

printf 'QML member corpus: duplicates, scope isolation, JS shadowing and declaration forms: OK\n'
