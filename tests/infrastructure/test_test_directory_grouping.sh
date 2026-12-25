#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TESTS="$ROOT/tests"
QML="$TESTS/qml"
CHECK="$ROOT/CHECK.sh"
fail() { printf 'Test directory grouping: %s\n' "$1" >&2; exit 1; }
expected_groups=(
  animation appearance audio bar calendar dashboard gmail hotkeys infrastructure launcher mopidy mouse
  notifications osd player runtime settings shared-ui storage system-monitor time timer weather
)
expected_qml_groups=(
  animation appearance audio bar calendar dashboard hotkeys launcher mopidy notifications osd
  player settings shared-ui system-monitor timer weather
)

[[ -f "$TESTS/TEST_GROUPS.md" ]] || fail 'test directory index is missing'
[[ -z "$(find "$ROOT" -maxdepth 1 -type f -name 'test_*.sh' -print -quit)" ]] ||
  fail 'standalone test scripts must not remain in the project root'
[[ -f "$TESTS/mopidy/test_mopidy_resume_mock.sh" ]] || fail 'Mopidy resume mock is not grouped under mopidy'
grep -Fq 'run_step "Mopidy resume mock" "$BASH" "$ROOT/tests/mopidy/test_mopidy_resume_mock.sh"' "$CHECK" ||
  fail 'Mopidy resume mock is not wired as the Mopidy run_step'
[[ "$(find "$TESTS" -maxdepth 1 -type f -name 'test_*.sh' | wc -l | tr -d ' ')" == 0 ]] ||
  fail 'flat test files must not return to tests/ root'

for group in "${expected_groups[@]}"; do
  [[ -d "$TESTS/$group" ]] || fail "test group is missing: $group"
  [[ -n "$(find "$TESTS/$group" -maxdepth 1 -type f -name 'test_*.sh' -print -quit)" ]] ||
    fail "test group has no test files: $group"
done

while IFS= read -r -d '' file; do
  relative="${file#"$TESTS/"}"
  group="${relative%%/*}"
  [[ "$relative" == */* ]] || fail "test is not inside a group directory: $relative"
  case " ${expected_groups[*]} " in
    *" $group "*) ;;
    *) fail "unknown test group: $group" ;;
  esac
done < <(find "$TESTS" -mindepth 2 -maxdepth 2 -type f -name 'test_*.sh' -print0 | sort -z)

all_tests="$(find "$TESTS" -type f -name 'test_*.sh' | wc -l | tr -d ' ')"
grouped_tests="$(find "$TESTS" -mindepth 2 -maxdepth 2 -type f -name 'test_*.sh' | wc -l | tr -d ' ')"
[[ "$all_tests" == "$grouped_tests" ]] ||
  fail "only $grouped_tests of $all_tests shell tests are grouped one level below tests/"
registered="$(grep -oE 'tests/[A-Za-z0-9_./-]+\.sh' "$CHECK" | sort -u | wc -l | tr -d ' ')"
[[ "$registered" == "$all_tests" ]] || fail "CHECK.sh registers $registered tests, found $all_tests shell test files"

for group in "${expected_qml_groups[@]}"; do
  [[ -d "$QML/$group" ]] || fail "QML feature group is missing: $group"
  [[ -n "$(find "$QML/$group" -maxdepth 1 -type f -name '*.qml' -print -quit)" ]] ||
    fail "QML feature group has no suites: $group"
done
while IFS= read -r -d '' suite; do
  relative="${suite#"$QML/"}"
  group="${relative%%/*}"
  [[ "$relative" == */* && "$relative" != */*/* ]] ||
    fail "QML suite must be directly inside one feature group: $relative"
  case " ${expected_qml_groups[*]} " in
    *" $group "*) ;;
    *) fail "unknown QML feature group: $group" ;;
  esac
done < <(find "$QML" -mindepth 2 -type f -name '*.qml' -print0 | sort -z)
all_qml="$(find "$QML" -type f -name '*.qml' | wc -l | tr -d ' ')"
grouped_qml="$(find "$QML" -mindepth 2 -maxdepth 2 -type f -name '*.qml' | wc -l | tr -d ' ')"
[[ "$all_qml" == "$grouped_qml" ]] ||
  fail "only $grouped_qml of $all_qml QML suites are grouped one level below tests/qml/"

# Executable test paths and QML suite names describe behavior, not release
# history. Historical implementation reports under tests/reports intentionally
# retain their release identifiers and are not test names or test directories.
versioned="$(
  {
    find "$TESTS" -type f -name 'test_*.sh' -printf '%P\n'
    find "$QML" -type f -name '*.qml' -printf 'qml/%P\n'
  } | grep -E '(^|[/_.-])v?[0-9]{3,}([/_.-]|$)' || true
)"
[[ -z "$versioned" ]] || fail "release-version identifiers remain in test paths or names: $versioned"
if grep -RIlE 'Test\.finish\("[^"]*[._-]v?[0-9]{3,}[-_."]' "$QML" --include='*.qml' >/dev/null 2>&1; then
  fail 'QML result markers must use stable suite names, not release versions'
fi
if grep -nE '^[[:space:]]*run_(test|step)[[:space:]].*([._-]v?[0-9]{3,})([[:space:]"/_-]|$)' "$CHECK" >/dev/null 2>&1; then
  fail 'CHECK registrations or labels must not embed release versions'
fi
[[ ! -d "$QML/migration" ]] || fail 'temporary QML migration directory must not return'
[[ ! -d "$TESTS/migration" ]] || fail 'historical migration audit directory must not return'
# QML functional suites must not inspect shell-test source or duplicate CHECK inventory assertions.
if grep -RIlE 'Qt\.resolvedUrl\([^)]*tests/|FileView[^\n]*tests/' "$QML" --include='*.qml' >/dev/null 2>&1; then
  fail 'QML suites must not read Bash test source or test-runner files'
fi

printf 'Test grouping: %s shell tests across %s groups; %s QML suites across %s feature groups; version-neutral names: OK\n' \
  "$all_tests" "${#expected_groups[@]}" "$all_qml" "${#expected_qml_groups[@]}"
