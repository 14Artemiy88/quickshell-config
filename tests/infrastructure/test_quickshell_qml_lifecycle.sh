#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
fail() { printf 'Quickshell QML lifecycle: %s\n' "$1" >&2; exit 1; }
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
INDEX="$ROOT/tests/qml/settings/search_index.qml"
SYNONYMS="$ROOT/tests/qml/settings/search_synonyms.qml"

[[ -x "$RUNNER" ]] || fail 'QML test runner is missing or not executable'
[[ -f "$INDEX" && -f "$SYNONYMS" ]] || fail 'Settings Search QML suites are missing'
bash -n "$RUNNER" || fail 'QML runner has invalid Bash syntax'

for qml in "$INDEX" "$SYNONYMS"; do
  if grep -Fq 'Qt.quit()' "$qml"; then
    fail "QML entrypoint must not depend on QQmlEngine::quit: ${qml##*/}"
  fi
done
grep -Fq 'Test.finish("settings-search-index", 3)' "$INDEX" ||
  fail 'Settings Search Index entrypoint lost its structured Test.finish contract'
grep -Fq 'Test.finish("settings-search-synonyms", 3)' "$SYNONYMS" ||
  fail 'Settings Search Synonyms entrypoint lost its structured Test.finish contract'

! grep -Fq 'Qt.quit()' "$ROOT/tests/qml/lib/TestAssertions.js" ||
  fail 'shared QML assertion helper still calls Qt.quit()'
grep -Fq 'QML_TEST_RESULT: PASS' "$ROOT/tests/qml/lib/TestAssertions.js" ||
  fail 'shared QML assertion helper does not emit PASS markers'
grep -Fq 'QML_TEST_RESULT: FAIL' "$ROOT/tests/qml/lib/TestAssertions.js" ||
  fail 'shared QML assertion helper does not emit FAIL markers'
grep -Fq '"$binary" --no-color -v --path "$stage_dir"' "$RUNNER" ||
  fail 'runner does not enable INFO output for QML result markers'
grep -Fq '"$binary" kill --pid "$pid"' "$RUNNER" ||
  fail 'runner does not request an instance-specific Quickshell IPC shutdown'
grep -Fq 'QML_TEST_RESULT: FAIL' "$RUNNER" || fail 'runner does not reject explicit QML failure markers'
grep -Fq 'QML_TEST_RESULT: PASS' "$RUNNER" || fail 'runner does not require explicit QML success markers'
grep -Fq 'SECONDS - started_at >= qml_timeout_seconds' "$RUNNER" || fail 'runner is missing its bounded runtime watchdog'
bash -n "$RUNNER" || fail 'QML runner has invalid Bash syntax'

# Exercise the marker-driven lifecycle with a mock Quickshell executable. Its
# runtime process remains alive after emitting PASS until the runner invokes
# `kill --pid` on that exact child PID, mirroring the real IPC control path.
MOCK_DIR="$(mktemp -d)"
trap 'rm -rf -- "$MOCK_DIR"' EXIT
MOCK_QS="$MOCK_DIR/quickshell-mock"
MOCK_KILL_LOG="$MOCK_DIR/kill.log"
MOCK_RUNTIME_PID="$MOCK_DIR/runtime.pid"
cat > "$MOCK_QS" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
if [[ "${1:-}" == kill ]]; then
    [[ "${2:-}" == --pid && -n "${3:-}" ]]
    printf '%s\n' "$3" >> "$QSW_FAKE_KILL_LOG"
    kill -TERM "$3"
    exit 0
fi
[[ "$1" == --no-color && "$2" == -v && "$3" == --path && -d "$4" && -f "$4/shell.qml" && -f "$4/project-shell.qml" ]]
trap 'exit 0' TERM
printf '%s\n' "$$" > "$QSW_FAKE_RUNTIME_PID"
printf 'QML_TEST_RESULT: PASS mock-lifecycle\n'
while :; do sleep 0.05; done
MOCK
chmod +x "$MOCK_QS"
QSW_FAKE_KILL_LOG="$MOCK_KILL_LOG" QSW_FAKE_RUNTIME_PID="$MOCK_RUNTIME_PID" \
    QUICKSHELL_BIN="$MOCK_QS" "$RUNNER" "$INDEX" | \
    grep -Fxq 'QML_TEST_RESULT: PASS mock-lifecycle' ||
    fail 'runner did not complete a marker-driven successful QML lifecycle'
[[ -s "$MOCK_KILL_LOG" ]] || fail 'runner did not send a PID-specific shutdown request'
[[ "$(cat "$MOCK_KILL_LOG")" == "$(cat "$MOCK_RUNTIME_PID")" ]] ||
    fail 'runner shutdown request did not target the exact launched runtime PID'

# Explicit failures must remain failures even though the runner also shuts the
# mock runtime down cleanly after observing its FAIL marker.
MOCK_QS_FAIL="$MOCK_DIR/quickshell-mock-fail"
cat > "$MOCK_QS_FAIL" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
if [[ "${1:-}" == kill ]]; then
    [[ "${2:-}" == --pid && -n "${3:-}" ]]
    kill -TERM "$3"
    exit 0
fi
trap 'exit 0' TERM
printf 'QML_TEST_RESULT: FAIL mock-lifecycle\n'
while :; do sleep 0.05; done
MOCK
chmod +x "$MOCK_QS_FAIL"
if QUICKSHELL_BIN="$MOCK_QS_FAIL" "$RUNNER" "$INDEX" >/dev/null 2>&1; then
    fail 'runner accepted a failing QML marker'
fi


# A suite that never emits a result must be stopped by the bounded watchdog.
MOCK_QS_HANG="$MOCK_DIR/quickshell-mock-hang"
cat > "$MOCK_QS_HANG" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
if [[ "${1:-}" == kill ]]; then
    [[ "${2:-}" == --pid && -n "${3:-}" ]]
    kill -TERM "$3"
    exit 0
fi
trap 'exit 0' TERM
while :; do sleep 0.05; done
MOCK
chmod +x "$MOCK_QS_HANG"
if QSW_QML_TIMEOUT_SECONDS=1 QUICKSHELL_BIN="$MOCK_QS_HANG" \
    "$RUNNER" "$INDEX" >/dev/null 2>&1; then
    fail 'runner accepted a QML runtime that never emitted a result marker'
else
    timeout_status=$?
    [[ "$timeout_status" -eq 124 ]] || fail "watchdog returned $timeout_status instead of 124"
fi

# A process that exits without an explicit marker is not a successful test.
MOCK_QS_EMPTY="$MOCK_DIR/quickshell-mock-empty"
cat > "$MOCK_QS_EMPTY" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
[[ "$1" == --no-color && "$2" == -v && "$3" == --path ]]
exit 0
MOCK
chmod +x "$MOCK_QS_EMPTY"
if QUICKSHELL_BIN="$MOCK_QS_EMPTY" "$RUNNER" "$INDEX" >/dev/null 2>&1; then
    fail 'runner accepted a runtime that exited without a result marker'
fi

printf 'Quickshell QML lifecycle: marker-driven shutdown, PID-specific IPC, timeout and result validation: OK\n'
