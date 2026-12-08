#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/audio/cava_outline_color_migration.qml"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -f "$SUITE" && -f "$SCHEMA" && -f "$DEFAULTS" ]] || {
    echo 'CAVA outline color migration QML suite sources are missing' >&2
    exit 1
}
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 1 ]] || {
    echo 'CAVA outline color migration suite must contain one explicit case' >&2
    exit 1
}
grep -Fq 'Test.finish("cava-outline-color-migration", 1)' "$SUITE" || {
    echo 'CAVA outline color migration suite case count is not finalized' >&2
    exit 1
}
grep -Fq 'legacy transparent CAVA outline migrates to width zero and colors accept hashless hex' "$SUITE" || {
    echo 'CAVA outline color migration scenario is missing' >&2
    exit 1
}
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_cava_outline_color_migration_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
    echo 'CAVA outline color migration QML suite must be registered exactly once' >&2
    exit 1
}
qsw_assert_contains "$SCHEMA" 'normalizeCavaOutlineSettings(p, !!isSparse)' 'CAVA outline colors migrate with the profile schema'
qsw_assert_contains "$SUITE" 'cavaBarOutlineWidth, 0' 'legacy transparent outline becomes width zero'
qsw_assert_contains "$SUITE" '"#a1b2c3"' 'hashless RGB input is canonicalized'
qsw_assert_delimiter_balance "$SUITE" 'CAVA outline color migration QML suite delimiters'
bash -n "$RUNNER"

if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || {
        printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2
        exit 1
    }
    printf 'SKIP: CAVA outline color migration QML suite not executed: %s\n' "$binary"
fi
printf 'CAVA outline color migration: one QML case registered and guarded: OK\n'
