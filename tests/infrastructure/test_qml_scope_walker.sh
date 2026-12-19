#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
WALKER="$ROOT/scripts/diagnostics/qml-scope-walker"
WALKER_AWK="$ROOT/scripts/diagnostics/qml-scope-walker.awk"
TOKENIZER="$ROOT/scripts/diagnostics/qml-tokenizer"
FIXTURES="$ROOT/tests/fixtures/qml-scope-walker"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT

[[ -x "$WALKER" && -f "$WALKER_AWK" ]] || { echo 'FAIL: scope walker is missing' >&2; exit 1; }
"$WALKER" --help >/dev/null
"$WALKER" "$FIXTURES/nested-scopes.qml" >"$TMP/scopes.tsv"
"$WALKER" "$FIXTURES/nested-scopes.qml" >"$TMP/scopes-repeat.tsv"
cmp -s "$TMP/scopes.tsv" "$TMP/scopes-repeat.tsv" || { echo 'FAIL: scope walker output is not deterministic' >&2; exit 1; }

qsw_assert_contains "$TMP/scopes.tsv" '# qml-scope-walker-tsv-v1;' 'scope stream declares its versioned TSV contract'
qsw_assert_contains "$TMP/scopes.tsv" $'SCOPE\tOPEN\t1\t0\tQML_OBJECT\tItem\tItem\t5\t6' 'root QML object is identified'
group_count="$(awk -F '\t' '$1 == "SCOPE" && $2 == "OPEN" && $5 == "QML_GROUP" { count++ } END { print count + 0 }' "$TMP/scopes.tsv")"
[[ "$group_count" == 2 ]] || { echo "FAIL: expected two group-property scopes (multiline and same-line), got $group_count" >&2; exit 1; }
qsw_assert_contains "$TMP/scopes.tsv" $'QML_GROUP\t\tanchors\t8\t13' 'multiline group property has its own scope kind'
qsw_assert_contains "$TMP/scopes.tsv" $'QML_BEHAVIOR\tBehavior\tBehavior on border.color\t44\t30' 'Behavior handles dotted target properties'
qsw_assert_contains "$TMP/scopes.tsv" $'QML_INLINE_COMPONENT\tRectangle\tInlineCard\t48\t37' 'inline component declaration is identified separately'
qsw_assert_contains "$TMP/scopes.tsv" $'QML_OBJECT\tConnections\tConnections\t34\t17' 'Connections is a QML object scope'
qsw_assert_contains "$TMP/scopes.tsv" $'QML_OBJECT\tPrimitives.StyledText\tPrimitives.StyledText\t59\t31' 'qualified QML type names remain intact'
qsw_assert_contains "$TMP/scopes.tsv" $'TOKEN\t7\tJS_BLOCK\t1\tIDENT\t20\t9\t20\t11\tif' 'JavaScript control blocks are distinct from QML scopes'
qsw_assert_contains "$TMP/scopes.tsv" $'TOKEN\t9\tJS_OBJECT\t1\tIDENT\t21\t29\t21\t34\tchild' 'JavaScript object literals remain within their JS parent scope'
qsw_assert_contains "$TMP/scopes.tsv" $'JS_BLOCK\t\t\t62\t34' 'typed JavaScript function return annotations do not become QML objects'
qsw_assert_not_contains "$TMP/scopes.tsv" $'QML_OBJECT\tvoid' 'void return type is not mistaken for a QML object type'
qsw_assert_contains "$TMP/scopes.tsv" $'TOKEN\t1\tQML_OBJECT\t1\tIDENT\t13\t18\t13\t30\tfallbackData' 'QML member tokens retain their owning object scope'
qsw_assert_not_contains "$TMP/scopes.tsv" 'JS_UNKNOWN' 'all fixture brace scopes have an explicit classification'
if grep -Eq '^SCOPE\t(OPEN|CLOSE)\t[^\t]*\t[^\t]*\t[^\t]*\t[^\t]*fake' "$TMP/scopes.tsv"; then
    echo 'FAIL: comment/string contents were interpreted as a scope label' >&2
    exit 1
fi

# Directly exercise the AWK walker with BusyBox when the applet is available.
if command -v busybox >/dev/null 2>&1 && busybox awk 'BEGIN { exit 0 }' >/dev/null 2>&1; then
    "$TOKENIZER" "$FIXTURES/nested-scopes.qml" >"$TMP/tokens.tsv"
    LC_ALL=C busybox awk -v input_file="$FIXTURES/nested-scopes.qml" -f "$WALKER_AWK" "$TMP/tokens.tsv" >"$TMP/busybox.tsv"
    cmp -s "$TMP/scopes.tsv" "$TMP/busybox.tsv" || {
        echo 'FAIL: BusyBox AWK scope output differs from configured system AWK' >&2
        exit 1
    }
fi

expect_scope_error() {
    local fixture="$1" expected="$2" status
    if "$WALKER" "$FIXTURES/$fixture" >"$TMP/invalid.out" 2>"$TMP/invalid.err"; then
        echo "FAIL: $fixture unexpectedly walked successfully" >&2
        return 1
    else
        status=$?
    fi
    [[ "$status" == 2 ]] || { echo "FAIL: $fixture returned $status instead of 2" >&2; return 1; }
    grep -Fq -- "$expected" "$TMP/invalid.err" || {
        printf 'FAIL: %s did not report %s\n' "$fixture" "$expected" >&2
        cat "$TMP/invalid.err" >&2
        return 1
    }
    grep -Eq ':[0-9]+:[0-9]+: ' "$TMP/invalid.err" || {
        printf 'FAIL: %s diagnostic lacks source coordinates\n' "$fixture" >&2
        return 1
    }
}

expect_scope_error unmatched-close.qml 'unmatched closing brace'
expect_scope_error unclosed-scope.qml 'unclosed QML_OBJECT scope'

if "$WALKER" >"$TMP/no-args.out" 2>"$TMP/no-args.err"; then
    echo 'FAIL: scope walker without input path unexpectedly succeeded' >&2
    exit 1
else
    status=$?
    [[ "$status" == 2 ]] || { echo "FAIL: no-argument status was $status, expected 2" >&2; exit 1; }
fi

printf 'QML scope walker classification, parentage, JS barriers and malformed-scope contracts: OK\n'
