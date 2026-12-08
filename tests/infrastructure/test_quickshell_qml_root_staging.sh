#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf -- "$TMP_DIR"' EXIT
fail() { printf 'QML config-root staging: %s\n' "$1" >&2; exit 1; }

cat > "$TMP_DIR/fake-quickshell" <<'FAKE'
#!/usr/bin/env bash
set -euo pipefail
[[ "$#" -eq 4 && "$1" == --no-color && "$2" == -v && "$3" == --path ]] || exit 90
stage="$4"
[[ -d "$stage" && -f "$stage/shell.qml" ]] || exit 91
[[ -f "$stage/project-shell.qml" ]] || exit 92
[[ -f "$stage/js/dashboard/DashboardCards.js" ]] || exit 93
[[ -f "$stage/components/Dashboard.qml" ]] || exit 94
[[ -f "$stage/tests/qml/lib/TestAssertions.js" ]] || exit 95
! grep -Eq '^[[:space:]]*import "\.\./|path: Qt\.resolvedUrl\(' "$stage/shell.qml" || exit 96

path_count=0
while IFS= read -r path_expr; do
    path="${path_expr#path: \"}"
    path="${path%\"}"
    [[ "$path" == "$stage/"* && -r "$path" ]] || exit 97
    path_count=$((path_count + 1))
done < <(grep -E 'FileView .*path: "' "$stage/shell.qml" | grep -oE 'path: "[^"]+"' || true)

case "${QSW_FAKE_EXPECT:-}" in
    dashboard)
        grep -Fq 'import "js/dashboard/DashboardCards.js" as DashboardCards' "$stage/shell.qml" || exit 98
        grep -Fq "path: \"$stage/components/Dashboard.qml\"" "$stage/shell.qml" || exit 99
        grep -Fq "path: \"$stage/components/WeatherForecastItem.qml\"" "$stage/shell.qml" || exit 100
        [[ "$path_count" -eq 4 ]] || exit 101
        ;;
    shell-source)
        grep -Fq "path: \"$stage/project-shell.qml\"" "$stage/shell.qml" || exit 102
        [[ "$path_count" -gt 0 ]] || exit 103
        ;;
    settings-search-index)
        grep -Fq 'import "tests/qml/lib/TestAssertions.js" as Test' "$stage/shell.qml" || exit 105
        grep -Fq 'import "js/settings/SettingsSearch.js" as Search' "$stage/shell.qml" || exit 106
        [[ "$path_count" -eq 0 ]] || exit 107
        ;;
    settings-search-synonyms)
        grep -Fq 'import "tests/qml/lib/TestAssertions.js" as Test' "$stage/shell.qml" || exit 108
        grep -Fq 'import "js/settings/SettingsSearch.js" as Search' "$stage/shell.qml" || exit 109
        grep -Fq "path: \"$stage/components/settings/SettingsSearchController.qml\"" "$stage/shell.qml" || exit 110
        [[ "$path_count" -eq 1 ]] || exit 111
        ;;
    all)
        # Every FileView path in each suite must be a real readable local file
        # beneath this run's staged root, never a qrc:/ or stale source path.
        ;;
    *) exit 104 ;;
esac
printf 'QML_TEST_RESULT: PASS staged config root\n'
FAKE
chmod +x "$TMP_DIR/fake-quickshell"

QSW_FAKE_EXPECT=dashboard QUICKSHELL_BIN="$TMP_DIR/fake-quickshell" \
    bash "$RUNNER" "$ROOT/tests/qml/dashboard/validators.qml" >/dev/null ||
    fail 'dashboard FileView paths were not rebased to readable staged filesystem files'

QSW_FAKE_EXPECT=shell-source QUICKSHELL_BIN="$TMP_DIR/fake-quickshell" \
    bash "$RUNNER" "$ROOT/tests/qml/settings/clock_widget_animation.qml" >/dev/null ||
    fail 'original project shell.qml was not preserved as a readable staged filesystem file'

QSW_FAKE_EXPECT=settings-search-index QUICKSHELL_BIN="$TMP_DIR/fake-quickshell" \
    bash "$RUNNER" "$ROOT/tests/qml/settings/search_index.qml" >/dev/null ||
    fail 'Settings Search index imports were not rebased under the staged config root'
QSW_FAKE_EXPECT=settings-search-synonyms QUICKSHELL_BIN="$TMP_DIR/fake-quickshell" \
    bash "$RUNNER" "$ROOT/tests/qml/settings/search_synonyms.qml" >/dev/null ||
    fail 'Settings Search synonym imports/FileView were not rebased under the staged config root'

# Relative suite arguments and unusual TMPDIR characters must not bypass
# project-relative import rebasing or break generated absolute FileView paths.
SPECIAL_TMP="$TMP_DIR/with spaces & # \"quotes\""
mkdir -p "$SPECIAL_TMP"
(
    cd "$ROOT"
    TMPDIR="$SPECIAL_TMP" QSW_FAKE_EXPECT=settings-search-index \
        QUICKSHELL_BIN="$TMP_DIR/fake-quickshell" \
        bash "$RUNNER" tests/qml/settings/search_index.qml >/dev/null
) || fail 'relative suite path or special-character TMPDIR broke QML staging'

suite_count=0
while IFS= read -r -d '' suite; do
    relative_suite="${suite#"$ROOT/"}"
    assertion_imports="$(grep -Fxc 'import "../lib/TestAssertions.js" as Test' "$suite" || true)"
    [[ "$assertion_imports" -eq 1 ]] ||
        fail "suite must import the shared QML assertion helper exactly once: $relative_suite"
    [[ "$(grep -Fc 'Test.begin()' "$suite" || true)" -eq 1 ]] ||
        fail "suite must initialize shared assertion state exactly once: $relative_suite"
    grep -Fq 'Test.runCase(' "$suite" || fail "suite has no explicit test cases: $relative_suite"
    grep -Fq 'Test.finish(' "$suite" || fail "suite has no result marker: $relative_suite"
    if grep -Eq 'function (has|contains)\(source, token, label\)' "$suite"; then
        fail "suite duplicates the shared source-token assertion helper: $relative_suite"
    fi
    if grep -Eq '^    function countLiteral\(' "$suite"; then
        fail "suite duplicates the shared literal-count helper: $relative_suite"
    fi
    QSW_FAKE_EXPECT=all QUICKSHELL_BIN="$TMP_DIR/fake-quickshell" \
        bash "$RUNNER" "$suite" >/dev/null ||
        fail "FileView staging failed for ${suite#"$ROOT/"}"
    suite_count=$((suite_count + 1))
done < <(find "$ROOT/tests/qml" -type f -name '*.qml' -print0 | sort -z)
grep -Fq 'function includesText(source, token, label)' "$ROOT/tests/qml/lib/TestAssertions.js" ||
    fail 'shared QML assertion helper is missing includesText'
grep -Fq 'function countLiteral(source, needle)' "$ROOT/tests/qml/lib/TestAssertions.js" ||
    fail 'shared QML assertion helper is missing countLiteral'
[[ "$suite_count" -gt 0 ]] || fail 'no QML test suites were discovered'

printf 'QML config-root staging: absolute FileView paths and readable staged files across %s QML suites: OK\n' "$suite_count"
