#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
CHECK="$ROOT/CHECK.sh"
fail() { printf 'CHECK runner finalization order: %s\n' "$1" >&2; exit 1; }

last_run_test="$(grep -nE '^[[:space:]]*run_test[[:space:]]+' "$CHECK" | tail -n 1 | cut -d: -f1)"
runner_check="$(grep -nF 'if ((CHECK_CURRENT != CHECK_TOTAL)); then' "$CHECK" | cut -d: -f1)"
failure_guard="$(grep -nF 'if ((CHECK_FAILED > 0 || CHECK_STEP_FAILED > 0)); then' "$CHECK" | cut -d: -f1)"
[[ -n "$last_run_test" && -n "$runner_check" && -n "$failure_guard" ]] || fail "runner finalization markers are incomplete"

((last_run_test < runner_check)) || fail "registration-count check runs before the last scheduled test"
((runner_check < failure_guard)) || fail "failure guard must follow the registration-count check"
((failure_guard > last_run_test)) || fail "failure guard can terminate CHECK before all tests execute"

grep -Fq 'if "$BASH" "$script" >"$CHECK_LOG" 2>&1; then' "$CHECK" || fail "tests must use the same Bash interpreter as CHECK.sh"
grep -Fq 'CHECK_TOTAL="$(grep -E' "$CHECK" || fail "CHECK total must filter run_test registrations"
grep -Fq 'show_success_output="${2:-false}"' "$CHECK" || fail "run_test must keep success-output reporting opt-in"
grep -Fq 'run_test "$ROOT/tests/infrastructure/test_qml_duplicate_scan_report_only.sh" true' "$CHECK" \
    || fail "the production duplicate report must be surfaced without changing other test output"
grep -Fq 'if [[ "$show_success_output" == "true" && -s "$CHECK_LOG" ]]; then' "$CHECK" \
    || fail "opt-in report-only test output is not surfaced after success"

# The test that protects this ordering must itself be part of the scheduled run.
grep -Fq 'tests/infrastructure/test_check_runner_finalization_order.sh' "$CHECK" || fail "ordering regression test is not registered"
grep -Fq 'run_test "$ROOT/tests/infrastructure/test_qml_duplicate_scan_cross_module_audit.sh"' "$CHECK" \
    || fail "QML cross-module audit is not part of the scheduled test run"

printf 'CHECK runner finalization follows all scheduled tests: OK\n'
