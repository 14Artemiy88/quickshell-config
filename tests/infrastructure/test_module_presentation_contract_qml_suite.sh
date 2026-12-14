#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/shared-ui/module_presentation_contract.qml"
HELPER="$ROOT/js/ModulePresentation.js"

[[ -x "$RUNNER" && -s "$SUITE" && -s "$HELPER" ]] || {
    echo 'Module-presentation QML suite, runner, or production helper is missing' >&2
    exit 1
}
[[ "$(grep -Fc 'Test.runCase(' "$SUITE" || true)" -eq 4 ]] || {
    echo 'Module-presentation QML suite must contain exactly four cases' >&2
    exit 1
}
grep -Fq 'Test.finish("shared-ui-module-presentation-contract", 4)' "$SUITE" || {
    echo 'Module-presentation QML suite result marker is incorrect' >&2
    exit 1
}
qsw_assert_delimiter_balance "$SUITE" 'Module-presentation QML suite delimiters'
qsw_assert_contains "$HELPER" 'function resolveMode(width, override, compactBreakpoint, wideBreakpoint)' 'QML suite exercises the production presentation resolver'
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_module_presentation_contract_qml_suite.sh"' "$ROOT/CHECK.sh" || true)"
[[ "$registered" -eq 1 ]] || {
    echo 'Module-presentation QML suite must be registered exactly once' >&2
    exit 1
}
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
    printf 'SKIP: Module-presentation QML suite not executed: %s\n' "$binary"
fi
printf 'Module-presentation QML suite: four presentation/host-context cases registered and guarded: OK\n'
