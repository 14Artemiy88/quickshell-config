#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
TOKENIZER="$ROOT/scripts/diagnostics/qml-tokenizer"
FIXTURES="$ROOT/tests/fixtures/qml-tokenizer"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT

[[ -x "$TOKENIZER" ]] || { echo 'FAIL: tokenizer is not executable' >&2; exit 1; }
"$TOKENIZER" --help >/dev/null
"$TOKENIZER" "$FIXTURES/lexical-features.qml" >"$TMP/tokens.tsv"
"$TOKENIZER" "$FIXTURES/lexical-features.qml" >"$TMP/tokens-repeat.tsv"
cmp -s "$TMP/tokens.tsv" "$TMP/tokens-repeat.tsv" || { echo 'FAIL: tokenizer output is not deterministic' >&2; exit 1; }

# BusyBox awk is a supported system-AWK alternative; verify identical output
# when its awk applet is available, without making BusyBox a dependency.
if command -v busybox >/dev/null 2>&1 && busybox awk 'BEGIN { exit 0 }' >/dev/null 2>&1; then
    LC_ALL=C busybox awk -v input_file="$FIXTURES/lexical-features.qml" \
        -f "$ROOT/scripts/diagnostics/qml-tokenizer.awk" >"$TMP/busybox.tsv"
    cmp -s "$TMP/tokens.tsv" "$TMP/busybox.tsv" || {
        echo 'FAIL: BusyBox awk output differs from the configured system awk' >&2
        exit 1
    }
fi

qsw_assert_contains "$TMP/tokens.tsv" '# qml-tokenizer-tsv-v1; columns are 1-based byte offsets; end positions are exclusive' 'token stream declares its stable TSV/coordinate contract'
qsw_assert_contains "$TMP/tokens.tsv" $'IDENT\t3\t1\t3\t5\tItem' 'token positions are 1-based and end-exclusive'
qsw_assert_contains "$TMP/tokens.tsv" $'STRING\t6\t35\t6\t65\t' 'single-quoted escaped string is one token'
qsw_assert_contains "$TMP/tokens.tsv" $'STRING\t8\t32\t9\t15\t' 'backslash line continuation preserves multiline string extent'
qsw_assert_contains "$TMP/tokens.tsv" $'TEMPLATE\t10\t' 'escaped template backtick is not treated as the terminator'
qsw_assert_contains "$TMP/tokens.tsv" $'REGEX\t15\t' 'regular-expression literal is emitted as one token'
qsw_assert_contains "$TMP/tokens.tsv" $'NUMBER\t19\t29\t19\t30\t1' 'numeric tokenizer does not absorb a following member-access dot'
qsw_assert_contains "$TMP/tokens.tsv" $'NUMBER\t19\t45\t19\t52\t1.25e-2' 'decimal exponent is preserved as one number token'
qsw_assert_contains "$TMP/tokens.tsv" $'NUMBER\t19\t55\t19\t62\t0xCA_FE' 'hexadecimal numeric separators are preserved'
qsw_assert_contains "$TMP/tokens.tsv" $'STRING\t25\t34\t25\t48\t"Привет"' 'UTF-8 string contents are preserved with byte-based columns'
qsw_assert_contains "$TMP/tokens.tsv" $'OP\t' 'operators have an independent token kind'
qsw_assert_not_contains "$TMP/tokens.tsv" 'fakeProperty' 'line-comment contents are omitted'
qsw_assert_not_contains "$TMP/tokens.tsv" 'fakeMember' 'block-comment contents are omitted'

string_count="$(awk -F '\t' '$1 == "STRING" { n++ } END { print n + 0 }' "$TMP/tokens.tsv")"
template_count="$(awk -F '\t' '$1 == "TEMPLATE" { n++ } END { print n + 0 }' "$TMP/tokens.tsv")"
regex_count="$(awk -F '\t' '$1 == "REGEX" { n++ } END { print n + 0 }' "$TMP/tokens.tsv")"
[[ "$string_count" == 4 ]] || { echo "FAIL: expected 4 string tokens, got $string_count" >&2; exit 1; }
[[ "$template_count" == 3 ]] || { echo "FAIL: expected 3 top-level template tokens, got $template_count" >&2; exit 1; }
[[ "$regex_count" == 2 ]] || { echo "FAIL: expected 2 regex tokens outside template literals, got $regex_count" >&2; exit 1; }

expect_lex_error() {
    local fixture="$1" expected="$2" status
    if "$TOKENIZER" "$FIXTURES/$fixture" >"$TMP/invalid.out" 2>"$TMP/invalid.err"; then
        echo "FAIL: $fixture unexpectedly tokenized successfully" >&2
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
        printf 'FAIL: %s error lacks source coordinates\n' "$fixture" >&2
        return 1
    }
}

expect_lex_error unterminated-string.qml 'unescaped line break in quoted string'
expect_lex_error unterminated-comment.qml 'unterminated block comment'
expect_lex_error unterminated-template.qml 'unterminated template literal'
expect_lex_error unterminated-interpolation.qml 'unterminated template interpolation'
expect_lex_error unterminated-regex.qml 'line break in regular-expression literal'

if "$TOKENIZER" >"$TMP/no-args.out" 2>"$TMP/no-args.err"; then
    echo 'FAIL: tokenizer without an input path unexpectedly succeeded' >&2
    exit 1
else
    status=$?
    [[ "$status" == 2 ]] || { echo "FAIL: no-argument status was $status, expected 2" >&2; exit 1; }
fi

printf 'QML tokenizer lexical, position, determinism and malformed-input contracts: OK\n'
