#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
COLLECTOR="$ROOT/scripts/diagnostics/qml-member-collector"
COLLECTOR_AWK="$ROOT/scripts/diagnostics/qml-member-collector.awk"
WALKER="$ROOT/scripts/diagnostics/qml-scope-walker"
FIXTURES="$ROOT/tests/fixtures/qml-member-collector"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT

[[ -x "$COLLECTOR" && -f "$COLLECTOR_AWK" && -x "$WALKER" ]] || {
    echo 'FAIL: member collector or its dependencies are missing' >&2
    exit 1
}
"$COLLECTOR" --help >/dev/null
"$COLLECTOR" "$FIXTURES/declarations.qml" >"$TMP/declarations.tsv"
"$COLLECTOR" "$FIXTURES/declarations.qml" >"$TMP/repeat.tsv"
cmp -s "$TMP/declarations.tsv" "$TMP/repeat.tsv" || {
    echo 'FAIL: member collector output is not deterministic' >&2
    exit 1
}

qsw_assert_contains "$TMP/declarations.tsv" '# qml-member-collector-tsv-v2;' 'collector declares a versioned TSV contract'
qsw_assert_contains "$TMP/declarations.tsv" $'MEMBER\t'"$FIXTURES/declarations.qml"$'\t1\tQML_OBJECT\tPROPERTY\ttitle\tstring\treadonly\t5\t14' 'readonly property reports name, type, modifier, scope and coordinates'
qsw_assert_contains "$TMP/declarations.tsv" $'MEMBER\t'"$FIXTURES/declarations.qml"$'\t1\tQML_OBJECT\tPROPERTY\tmodel\talias\trequired\t6\t14' 'required alias property is collected'
qsw_assert_contains "$TMP/declarations.tsv" $'MEMBER\t'"$FIXTURES/declarations.qml"$'\t1\tQML_OBJECT\tPROPERTY\tcontent\tlist<Item>\tdefault\t7\t13' 'default generic property type is collected'
qsw_assert_contains "$TMP/declarations.tsv" $'MEMBER\t'"$FIXTURES/declarations.qml"$'\t1\tQML_OBJECT\tSIGNAL\tactivated\t\t\t10\t5' 'signal declaration is collected'
qsw_assert_contains "$TMP/declarations.tsv" $'MEMBER\t'"$FIXTURES/declarations.qml"$'\t1\tQML_OBJECT\tFUNCTION\tformat\tstring\t\t13\t5' 'function and its QML return annotation are collected'
qsw_assert_contains "$TMP/declarations.tsv" $'MEMBER\t'"$FIXTURES/declarations.qml"$'\t1\tQML_OBJECT\tHANDLER\tonWidthChanged\t\t\t24\t5' 'legacy onX handler syntax is collected'
qsw_assert_contains "$TMP/declarations.tsv" $'MEMBER\t'"$FIXTURES/declarations.qml"$'\t7\tQML_OBJECT\tHANDLER\tonVisibleChanged\tfunction\t\t31\t9' 'function onX handler syntax is normalized to HANDLER'
qsw_assert_contains "$TMP/declarations.tsv" $'MEMBER\t'"$FIXTURES/declarations.qml"$'\t10\tQML_BEHAVIOR\tPROPERTY\tactiveAnimation\tbool' 'Behavior object declarations are collected in their own scope'
qsw_assert_contains "$TMP/declarations.tsv" $'MEMBER\t'"$FIXTURES/declarations.qml"$'\t13\tQML_INLINE_COMPONENT\tPROPERTY\trepeated\tint' 'inline component declarations are collected'
qsw_assert_contains "$TMP/declarations.tsv" $'MEMBER\t'"$FIXTURES/declarations.qml"$'\t15\tQML_OBJECT\tPROPERTY\trepeated\tint' 'same member name in sibling QML object has a distinct scope'
[[ "$(awk -F '\t' '$1 == "MEMBER" { n++ } END { print n + 0 }' "$TMP/declarations.tsv")" == 18 ]] || {
    echo 'FAIL: unexpected declaration count in nested fixture' >&2
    cat "$TMP/declarations.tsv" >&2
    exit 1
}
qsw_assert_not_contains "$TMP/declarations.tsv" $'FUNCTION\tinner' 'JavaScript nested function is not collected as a QML member'
qsw_assert_not_contains "$TMP/declarations.tsv" $'HANDLER\tonClicked' 'JavaScript object-literal field is not collected as a QML handler'
qsw_assert_not_contains "$TMP/declarations.tsv" $'PROPERTY\tproperty' 'JavaScript object-literal field is not collected as a QML property'


# Qualified attached-property handlers are first-class members. Their full
# namespace path is retained, and the declaration is anchored at the qualifier.
ATTACHED="$ROOT/tests/fixtures/qml-member-corpus/attached-handlers.qml"
"$COLLECTOR" "$ATTACHED" >"$TMP/attached.tsv"
[[ "$(awk -F '\t' '$1 == "MEMBER" && $5 == "ATTACHED_HANDLER" && $6 == "Component.onCompleted" { n++ } END { print n + 0 }' "$TMP/attached.tsv")" == 3 ]] || {
    echo 'FAIL: all Component.onCompleted attached handlers should be collected' >&2
    cat "$TMP/attached.tsv" >&2
    exit 1
}
[[ "$(awk -F '\t' '$1 == "MEMBER" && $5 == "ATTACHED_HANDLER" && $6 == "Accessible.onPressAction" { n++ } END { print n + 0 }' "$TMP/attached.tsv")" == 2 ]] || {
    echo 'FAIL: Accessible.onPressAction paths should be collected in their own scopes' >&2
    exit 1
}
[[ "$(awk -F '\t' '$1 == "MEMBER" && $5 == "ATTACHED_HANDLER" && $6 == "Keys.onPressed" { n++ } END { print n + 0 }' "$TMP/attached.tsv")" == 1 ]] || {
    echo 'FAIL: Keys.onPressed attached handler was not collected' >&2
    exit 1
}
qsw_assert_not_contains "$TMP/attached.tsv" 'onFakeChanged' 'JavaScript attached-looking object fields are excluded'

"$COLLECTOR" "$FIXTURES/same-line.qml" >"$TMP/same-line.tsv"
qsw_assert_contains "$TMP/same-line.tsv" $'PROPERTY\tfirst\tint' 'first same-line property is collected'
qsw_assert_contains "$TMP/same-line.tsv" $'PROPERTY\tsecond\tbool\treadonly' 'semicolon-separated readonly property is collected'
qsw_assert_contains "$TMP/same-line.tsv" $'PROPERTY\tchildren\tlist<QtObject>\trequired' 'required generic property is collected'
qsw_assert_contains "$TMP/same-line.tsv" $'PROPERTY\ttarget\tQtObject\treadonly,required' 'multiple property modifiers are retained'
qsw_assert_contains "$TMP/same-line.tsv" $'HANDLER\tonRefreshChanged\tfunction' 'function-form signal handler is recognized'
qsw_assert_contains "$TMP/same-line.tsv" $'HANDLER\tonTriggered' 'legacy signal handler is recognized'
qsw_assert_contains "$TMP/same-line.tsv" $'PROPERTY\tcallback\tvar' 'multiline function-valued property remains a property'
qsw_assert_not_contains "$TMP/same-line.tsv" $'FUNCTION\tlocalCallback' 'named function expression after a binding colon is not collected as a member'

# The collector must preserve the walker's scope boundary errors.
for fixture in unmatched-close.qml unclosed-scope.qml; do
    cp "$ROOT/tests/fixtures/qml-scope-walker/$fixture" "$TMP/$fixture"
    if "$COLLECTOR" "$TMP/$fixture" >"$TMP/invalid.out" 2>"$TMP/invalid.err"; then
        echo "FAIL: $fixture unexpectedly collected declarations" >&2
        exit 1
    else
        status=$?
    fi
    [[ "$status" == 2 ]] || { echo "FAIL: $fixture returned $status instead of 2" >&2; exit 1; }
done

if command -v busybox >/dev/null 2>&1 && busybox awk 'BEGIN { exit 0 }' >/dev/null 2>&1; then
    for busybox_fixture in "$FIXTURES/declarations.qml" "$ROOT/tests/fixtures/qml-member-corpus/attached-handlers.qml"; do
        fixture_name="$(basename -- "$busybox_fixture")"
        "$WALKER" "$busybox_fixture" >"$TMP/scopes-$fixture_name.tsv"
        LC_ALL=C busybox awk -v input_file="$busybox_fixture" -f "$COLLECTOR_AWK" "$TMP/scopes-$fixture_name.tsv" >"$TMP/busybox-$fixture_name.tsv"
        "$COLLECTOR" "$busybox_fixture" >"$TMP/system-$fixture_name.tsv"
        cmp -s "$TMP/system-$fixture_name.tsv" "$TMP/busybox-$fixture_name.tsv" || {
            echo "FAIL: BusyBox AWK member collector output differs for $fixture_name" >&2
            exit 1
        }
    done
fi

if "$COLLECTOR" >"$TMP/no-args.out" 2>"$TMP/no-args.err"; then
    echo 'FAIL: collector without input path unexpectedly succeeded' >&2
    exit 1
else
    status=$?
    [[ "$status" == 2 ]] || { echo "FAIL: no-args status was $status, expected 2" >&2; exit 1; }
fi

printf 'QML member collection, declaration metadata, scope isolation and malformed-input contracts: OK\n'
