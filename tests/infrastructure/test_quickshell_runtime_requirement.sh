#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
fail() { printf 'Quickshell required-runtime gate: %s\n' "$1" >&2; exit 1; }

[[ -x "$RUNNER" ]] || fail 'QML test runner is missing or not executable'
bash -n "$RUNNER" || fail 'QML test runner has invalid Bash syntax'

MISSING="$ROOT/tests/.quickshell-intentionally-missing"
rm -f -- "$MISSING"

# Default mode remains portable for CI environments that intentionally do not
# install Quickshell: absence is a distinct skip status (77).
if QUICKSHELL_BIN="$MISSING" "$RUNNER" --resolve >/dev/null 2>&1; then
    fail 'default resolver accepted a missing runtime'
else
    status=$?
    [[ "$status" -eq 77 ]] || fail "default missing-runtime status was $status, expected 77"
fi

# Required mode is the explicit Plasma migration-validation gate: it must not
# silently convert an unavailable runtime into a skip.
if QSW_REQUIRE_QUICKSHELL=1 QUICKSHELL_BIN="$MISSING" "$RUNNER" --resolve >/dev/null 2>&1; then
    fail 'required resolver accepted a missing runtime'
else
    status=$?
    [[ "$status" -eq 1 ]] || fail "required missing-runtime status was $status, expected 1"
fi

# The same rule applies when launching an actual QML test file, not just when
# probing the binary. The file is deliberately minimal and is never executed.
TMP="$(mktemp)"
trap 'rm -f -- "$TMP"' EXIT
printf '%s\n' 'import QtQml' 'QtObject {}' > "$TMP"
if QSW_REQUIRE_QUICKSHELL=1 QUICKSHELL_BIN="$MISSING" "$RUNNER" "$TMP" >/dev/null 2>&1; then
    fail 'required QML launch accepted a missing runtime'
else
    status=$?
    [[ "$status" -eq 1 ]] || fail "required QML launch status was $status, expected 1"
fi

# A present runtime still passes in required mode and the QML result marker is
# preserved; the gate changes only unavailable-runtime handling.
MOCK_DIR="$(mktemp -d)"
trap 'rm -f -- "$TMP"; rm -rf -- "$MOCK_DIR"' EXIT
MOCK_QS="$MOCK_DIR/quickshell-mock"
cat > "$MOCK_QS" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
[[ "$1" == --no-color && "$2" == -v && "$3" == --path && -d "$4" && -f "$4/shell.qml" && -f "$4/project-shell.qml" ]]
printf 'QML_TEST_RESULT: PASS required-mode-mock\n'
MOCK
chmod +x "$MOCK_QS"
QSW_REQUIRE_QUICKSHELL=1 QUICKSHELL_BIN="$MOCK_QS" "$RUNNER" "$TMP" | grep -Fxq 'QML_TEST_RESULT: PASS required-mode-mock'

printf 'Quickshell required-runtime gate: default SKIP preserved; required mode fails closed and accepts a valid runtime: OK\n'
