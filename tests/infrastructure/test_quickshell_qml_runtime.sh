#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
fail() { printf 'Quickshell QML runtime: %s\n' "$1" >&2; exit 1; }
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
INDEX="$ROOT/tests/qml/settings/search_index.qml"
SYNONYMS="$ROOT/tests/qml/settings/search_synonyms.qml"

[[ -x "$RUNNER" ]] || fail 'QML test runner is missing or not executable'
[[ -f "$INDEX" && -f "$SYNONYMS" ]] || fail 'one or more Settings Search QML suites are missing'
bash -n "$RUNNER" || fail 'QML test runner has invalid Bash syntax'

# Keep the Settings Search suites tied to the actual production JavaScript resources.
grep -Fq 'import "../../../js/settings/SettingsSearch.js" as Search' "$INDEX" ||
  fail 'index test does not import the production SettingsSearch resource'
grep -Fq 'import "../../../js/settings/SettingsPageRegistry.js" as Registry' "$SYNONYMS" ||
  fail 'synonym test does not import the production SettingsPageRegistry resource'
grep -Fq 'import "../../../js/settings/SettingsSearch.js" as Search' "$SYNONYMS" ||
  fail 'synonym test does not import the production SettingsSearch resource'
grep -Fq 'weather settings rank above module geometry' "$INDEX" ||
  fail 'index test lost page-context ranking coverage'
grep -Fq 'all registered subtabs expose targeted synonyms' "$SYNONYMS" ||
  fail 'synonym test lost full subtab-catalog coverage'
grep -Fq 'Test.finish("settings-search-index", 3)' "$INDEX" ||
  fail 'index QML suite has no structured finish marker'
grep -Fq 'Test.finish("settings-search-synonyms", 3)' "$SYNONYMS" ||
  fail 'synonym QML suite has no structured finish marker'

# The production Settings Search controller remains connected to page and subtab metadata.
CONTROLLER="$ROOT/components/settings/SettingsSearchController.qml"
grep -Fq 'pageKeywords: pageKeywords' "$CONTROLLER" ||
  fail 'page-level keyword propagation source contract is missing'
grep -Fq 'keyTerms, keywords].join(" ")' "$CONTROLLER" ||
  fail 'page and subtab keyword aggregation source contract is missing'

# Exercise the launcher protocol with a fake executable. This validates argument
# passing, timeout wrapping, result-marker handling and exit-status propagation,
# but is explicitly not a substitute for running the actual Quickshell runtime.
MOCK_DIR="$(mktemp -d)"
trap 'rm -rf -- "$MOCK_DIR"' EXIT
MOCK_QS="$MOCK_DIR/quickshell-mock"
cat > "$MOCK_QS" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
[[ "$1" == --no-color && "$2" == -v && "$3" == --path ]]
[[ -d "$4" && -f "$4/shell.qml" && -f "$4/project-shell.qml" ]]
printf 'QML_TEST_RESULT: PASS mock-runtime-protocol\n'
MOCK
chmod +x "$MOCK_QS"
QUICKSHELL_BIN="$MOCK_QS" "$RUNNER" "$INDEX" | grep -Fq 'QML_TEST_RESULT: PASS mock-runtime-protocol' ||
  fail 'runner protocol mock did not produce the pass marker'

MOCK_QS_FAIL="$MOCK_DIR/quickshell-mock-fail"
cat > "$MOCK_QS_FAIL" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf 'QML_TEST_RESULT: FAIL mock-runtime-protocol\n'
exit 23
MOCK
chmod +x "$MOCK_QS_FAIL"
if QUICKSHELL_BIN="$MOCK_QS_FAIL" "$RUNNER" "$INDEX" >/dev/null 2>&1; then
  fail 'runner accepted a failing runtime exit status'
else
  mock_status=$?
  [[ $mock_status -eq 23 ]] || fail "runner did not preserve runtime exit status (got $mock_status)"
fi

if resolved="$($RUNNER --resolve 2>&1)"; then
  printf 'Quickshell runtime available: %s\n' "$resolved"
else
  status=$?
  [[ $status -eq 77 ]] || fail "runtime resolution returned unexpected status $status: $resolved"
  printf 'SKIP: Quickshell runtime unavailable; actual Settings Search suites are run by the dedicated functional guard: %s\n' "$resolved"
fi

printf 'Quickshell QML runtime: imports, coverage contracts and launcher protocol: OK\n'
