#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export QSW_TEST_ROOT="$ROOT"
source "$ROOT/tests/lib/assertions.sh"
workflow="$ROOT/.github/workflows/checks.yml"
check="$ROOT/CHECK.sh"
qsw_assert_contains "$workflow" '  push:' 'push trigger'
qsw_assert_contains "$workflow" '  pull_request:' 'pull request trigger'
qsw_assert_contains "$workflow" '  workflow_dispatch:' 'manual dispatch'
qsw_assert_contains "$workflow" '  schedule:' 'weekly schedule'
qsw_assert_contains "$workflow" 'bash CHECK.sh 2>&1 | tee' 'full suite runner'
qsw_assert_contains "$workflow" 'actions/upload-artifact@v7' 'failure log upload'
qsw_assert_contains "$workflow" '  contents: read' 'read-only permissions'
qsw_assert_contains "$workflow" '  cancel-in-progress: true' 'concurrency cancellation'
qsw_assert_contains "$workflow" '    timeout-minutes: 30' 'bounded runtime'
qsw_assert_contains "$check" 'tests/infrastructure/test_ci_test_coverage.sh' 'CI coverage guard registration'
