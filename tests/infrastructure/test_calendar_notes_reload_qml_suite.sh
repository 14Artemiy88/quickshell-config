#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/calendar/notes_reload.qml"
SERVICE="$ROOT/services/CalendarNotes.qml"
GENERAL="$ROOT/components/settings/sections/SettingsGeneralSection.qml"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -s "$SUITE" && -s "$SERVICE" && -s "$GENERAL" ]] || {
  echo 'Calendar-notes reload QML suite or production sources are missing' >&2
  exit 1
}
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 3 ]] || {
  echo 'Calendar-notes reload QML suite must contain three cases' >&2
  exit 1
}
grep -Fq 'Test.finish("calendar-notes-reload", 3)' "$SUITE" || {
  echo 'Calendar-notes reload QML suite result marker is incorrect' >&2
  exit 1
}
qsw_assert_delimiter_balance "$SUITE" 'Calendar-notes reload QML suite delimiters'
qsw_assert_delimiter_balance "$SERVICE" 'CalendarNotes service delimiters'
qsw_assert_delimiter_balance "$GENERAL" 'Settings General QML delimiters'
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_calendar_notes_reload_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
  echo 'Calendar-notes reload QML suite must be registered exactly once' >&2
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
  printf 'SKIP: Calendar-notes reload QML suite not executed: %s\n' "$binary"
fi
printf 'Calendar-notes reload QML suite: three cases registered and guarded: OK\n'
