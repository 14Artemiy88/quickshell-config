#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
fail() { printf 'Settings Search QML suites: %s\n' "$1" >&2; exit 1; }
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
INDEX_QML="$ROOT/tests/qml/settings/search_index.qml"
SYNONYMS_QML="$ROOT/tests/qml/settings/search_synonyms.qml"
INTEGRATION_QML="$ROOT/tests/qml/settings/search_integration.qml"
CHECK="$ROOT/CHECK.sh"
source "$ROOT/tests/lib/assertions.sh"

[[ -x "$RUNNER" ]] || fail 'Quickshell QML runner is missing or not executable'
[[ -f "$CHECK" ]] || fail 'CHECK.sh is missing'

for qml in "$INDEX_QML" "$SYNONYMS_QML" "$INTEGRATION_QML"; do
  [[ -f "$qml" ]] || fail "QML suite is missing: ${qml##*/}"
  grep -Fq 'import "../../../js/settings/SettingsSearch.js" as Search' "$qml" || fail "suite does not import production SettingsSearch.js: ${qml##*/}"
  grep -Fq 'import "../lib/TestAssertions.js" as Test' "$qml" || fail "suite does not use shared QML assertions: ${qml##*/}"
  expected_cases=3
  [[ "$qml" == "$INTEGRATION_QML" ]] && expected_cases=7
  [[ "$(grep -c 'Test\.runCase(' "$qml" || true)" -eq "$expected_cases" ]] || fail "suite must expose $expected_cases explicit cases: ${qml##*/}"
  qsw_assert_delimiter_balance "$qml" "QML suite delimiters: ${qml##*/}" || fail "unbalanced QML suite: ${qml##*/}"
  while IFS= read -r import_path; do
    [[ -n "$import_path" ]] || continue
    [[ -f "$(dirname "$qml")/$import_path" || -d "$(dirname "$qml")/$import_path" ]] ||
      fail "relative QML import does not resolve in ${qml##*/}: $import_path"
  done < <(sed -nE 's/^import "([^\"]+)"( as [A-Za-z_][A-Za-z0-9_]*)?$/\1/p' "$qml")
  while IFS= read -r resource_path; do
    [[ -n "$resource_path" ]] || continue
    [[ -f "$(dirname "$qml")/$resource_path" ]] || fail "FileView resource does not resolve in ${qml##*/}: $resource_path"
  done < <(sed -nE 's/.*Qt\.resolvedUrl\("([^\"]+)"\).*/\1/p' "$qml")
done

grep -Fq 'Test.finish("settings-search-index", 3)' "$INDEX_QML" || fail 'index suite does not finish its three parity cases'
grep -Fq 'Test.finish("settings-search-synonyms", 3)' "$SYNONYMS_QML" || fail 'synonym suite does not finish its three parity cases'
grep -Fq 'Test.finish("settings-search-integration", 7)' "$INTEGRATION_QML" || fail 'integration suite does not finish its seven interaction cases'
grep -Fq 'function openSettingsSearch()' "$INTEGRATION_QML" || fail 'integration suite does not verify the Ctrl+F search lifecycle'
grep -Fq 'sequence: "Ctrl+F"' "$INTEGRATION_QML" || fail 'integration suite does not verify the Settings-window shortcut'
grep -Fq 'SettingsGroup page roots retain subtab route, wallpaper heading and breadcrumb search' "$INTEGRATION_QML" || fail 'integration suite does not reproduce the Launcher Wallpapers search/subtab regression'
grep -Fq 'pageRoot.settingsSearchSubTabIndex' "$ROOT/js/settings/SettingsSearchRouting.js" || fail 'search route helper drops the subtab index stored on a SettingsGroup page root'
grep -Fq 'pageRoot.heading' "$ROOT/js/settings/SettingsSearchRouting.js" || fail 'search route helper drops the heading stored on a SettingsGroup page root'

# The suites exercise the real search controller source and page/subtab alias inputs.
grep -Fq 'controllerSource.text()' "$SYNONYMS_QML" || fail 'synonym suite does not read the real search controller source'
grep -Fq 'pageKeywords: pageKeywords' "$SYNONYMS_QML" || fail 'synonym suite does not verify page-context metadata'
grep -Fq 'keyTerms: [targetKey, explicitId, keyTerms, keywords].join(" ")' "$SYNONYMS_QML" || fail 'synonym suite does not verify page/subtab alias scoring input'

registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_settings_search_qml_suites.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || fail 'Settings Search QML suite guard must be registered exactly once'

bash -n "$RUNNER" || fail 'shared QML runner has invalid Bash syntax'
if resolved="$("$RUNNER" --resolve 2>&1)"; then
  printf 'Quickshell runtime available: %s\n' "$resolved"
  "$RUNNER" "$INDEX_QML"
  "$RUNNER" "$SYNONYMS_QML"
  "$RUNNER" "$INTEGRATION_QML"
else
  status=$?
  [[ "$status" -eq 77 ]] || fail "runtime resolution failed unexpectedly (exit $status): $resolved"
  printf 'SKIP: Settings Search QML suites not executed because Quickshell is unavailable: %s\n' "$resolved"
fi

printf 'Settings Search QML suites: 3 production-module suites, including shortcut lifecycle integration: OK\n'
