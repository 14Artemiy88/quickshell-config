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

# Invalid timeout configuration must be rejected before starting Quickshell.
MOCK_QS_INVALID_TIMEOUT="$MOCK_DIR/quickshell-mock-invalid-timeout"
MOCK_LAUNCH_LOG="$MOCK_DIR/invalid-timeout-launched"
cat > "$MOCK_QS_INVALID_TIMEOUT" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf 'launched\n' > "$QSW_FAKE_LAUNCH_LOG"
MOCK
chmod +x "$MOCK_QS_INVALID_TIMEOUT"
if QSW_QML_TIMEOUT_SECONDS=0 QSW_FAKE_LAUNCH_LOG="$MOCK_LAUNCH_LOG" \
    QUICKSHELL_BIN="$MOCK_QS_INVALID_TIMEOUT" "$RUNNER" "$INDEX" >/dev/null 2>&1; then
    fail 'runner accepted a zero QML timeout'
else
    invalid_timeout_status=$?
    [[ "$invalid_timeout_status" -eq 2 ]] ||
        fail "invalid timeout returned $invalid_timeout_status instead of 2"
fi
[[ ! -e "$MOCK_LAUNCH_LOG" ]] || fail 'runner launched Quickshell before validating its timeout setting'

# An external TERM must use PID-specific IPC and finish cleanup before exit.
MOCK_QS_SIGNAL="$MOCK_DIR/quickshell-mock-signal"
MOCK_SIGNAL_PID="$MOCK_DIR/signal-runtime.pid"
MOCK_SIGNAL_STOPPED="$MOCK_DIR/signal-runtime.stopped"
MOCK_SIGNAL_KILL_LOG="$MOCK_DIR/signal-kill.log"
MOCK_SIGNAL_STAGE="$MOCK_DIR/signal-stage.path"
cat > "$MOCK_QS_SIGNAL" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
if [[ "${1:-}" == kill ]]; then
    [[ "${2:-}" == --pid && -n "${3:-}" ]]
    printf '%s\n' "$3" >> "$QSW_FAKE_SIGNAL_KILL_LOG"
    kill -TERM "$3"
    exit 0
fi
[[ "$1" == --no-color && "$2" == -v && "$3" == --path ]]
printf '%s\n' "$$" > "$QSW_FAKE_SIGNAL_PID"
printf '%s\n' "$4" > "$QSW_FAKE_SIGNAL_STAGE"
trap 'printf stopped > "$QSW_FAKE_SIGNAL_STOPPED"; exit 0' TERM
while :; do sleep 0.05; done
MOCK
chmod +x "$MOCK_QS_SIGNAL"
QSW_FAKE_SIGNAL_PID="$MOCK_SIGNAL_PID" \
QSW_FAKE_SIGNAL_STOPPED="$MOCK_SIGNAL_STOPPED" \
QSW_FAKE_SIGNAL_KILL_LOG="$MOCK_SIGNAL_KILL_LOG" \
QSW_FAKE_SIGNAL_STAGE="$MOCK_SIGNAL_STAGE" \
QUICKSHELL_BIN="$MOCK_QS_SIGNAL" "$RUNNER" "$INDEX" >"$MOCK_DIR/signal-runner.log" 2>&1 &
SIGNAL_RUNNER_PID=$!
for ((attempt = 0; attempt < 100; attempt++)); do
    [[ -s "$MOCK_SIGNAL_PID" ]] && break
    sleep 0.05
done
[[ -s "$MOCK_SIGNAL_PID" ]] || {
    kill -TERM "$SIGNAL_RUNNER_PID" 2>/dev/null || true
    wait "$SIGNAL_RUNNER_PID" 2>/dev/null || true
    fail 'signal lifecycle mock runtime did not start'
}
kill -TERM "$SIGNAL_RUNNER_PID"
if wait "$SIGNAL_RUNNER_PID"; then
    fail 'runner ignored an external TERM signal'
else
    signal_status=$?
    [[ "$signal_status" -eq 143 ]] || fail "TERM shutdown returned $signal_status instead of 143"
fi
[[ -s "$MOCK_SIGNAL_KILL_LOG" ]] || fail 'TERM cleanup did not request PID-specific Quickshell shutdown'
[[ "$(cat "$MOCK_SIGNAL_KILL_LOG")" == "$(cat "$MOCK_SIGNAL_PID")" ]] ||
    fail 'TERM cleanup targeted a different PID than the launched runtime'
[[ -f "$MOCK_SIGNAL_STOPPED" ]] || fail 'TERM cleanup did not stop the mock runtime process'
SIGNAL_STAGE_DIR="$(cat "$MOCK_SIGNAL_STAGE")"
[[ ! -d "$SIGNAL_STAGE_DIR" ]] || fail 'TERM cleanup left the staged QML config directory behind'

printf 'Quickshell QML lifecycle: marker-driven shutdown, PID-specific IPC, timeout, invalid config and signal cleanup: OK\n'
