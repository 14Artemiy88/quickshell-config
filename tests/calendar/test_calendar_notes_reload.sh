#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SERVICE="$ROOT/services/CalendarNotes.qml"
GENERAL="$ROOT/components/settings/sections/SettingsGeneralSection.qml"
SUITE="$ROOT/tests/qml/calendar/notes_reload.qml"
CHECK="$ROOT/CHECK.sh"

for file in "$SERVICE" "$GENERAL" "$SUITE"; do
  [[ -s "$file" ]] || { printf 'Calendar notes reload: missing %s\n' "$file" >&2; exit 1; }
done

qsw_assert_contains "$SERVICE" 'property bool reloadPending: false' 'reload requests are coalesced while a read is active'
qsw_assert_contains "$SERVICE" 'function reload()' 'CalendarNotes exposes an explicit reload operation'
qsw_assert_contains "$SERVICE" 'if (notesRead.running)' 'an in-flight read is not interrupted'
qsw_assert_contains "$SERVICE" 'root.reloadPending = true' 'a newer storage path schedules a follow-up read'
qsw_assert_contains "$SERVICE" 'notesRead.running = true' 'reload starts the storage script again'
qsw_assert_contains "$SERVICE" 'running: false' 'the storage process is started only through reload'
qsw_assert_contains "$SERVICE" 'if (root.reloadPending)' 'process completion checks for a queued reload'
qsw_assert_contains "$SERVICE" 'root.reload()' 'the queued read uses the common reload path'
qsw_assert_contains "$SERVICE" 'Component.onCompleted: {' 'the initial load uses the same reload path'
qsw_assert_contains "$GENERAL" 'if (completedId === "calendarNotes")' 'only a calendar-notes relocation requests a notes refresh'
qsw_assert_contains "$GENERAL" 'CalendarNotes.reload()' 'successful storage relocation refreshes the singleton'
qsw_assert_not_contains "$SERVICE" 'root.entries = ({})' 'reload keeps the last usable notes visible while reading'
qsw_assert_contains "$SUITE" 'Test.finish("calendar-notes-reload", 3)' 'QML suite has its expected result marker'

# Exercise the exact storage relocation path used by the General settings page.
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
export HOME="$TMP/home" XDG_CONFIG_HOME="$TMP/config" XDG_DATA_HOME="$TMP/data"
export XDG_STATE_HOME="$TMP/state" XDG_CACHE_HOME="$TMP/cache" XDG_RUNTIME_DIR="$TMP/runtime"
export QS_PROJECT_DIR="$ROOT"
mkdir -p "$HOME" "$TMP/custom-notes"
"$ROOT/scripts/calendar_notes" set 2026-12-04 'note before relocation' >/dev/null
TARGET="$TMP/custom-notes/calendar-notes.json"
"$ROOT/scripts/storage_paths" set calendarNotes "$TARGET" > "$TMP/relocation.json"
jq -e '.ok == true' "$TMP/relocation.json" >/dev/null
jq -e '."2026-12-04" == "note before relocation"' "$TARGET" >/dev/null
"$ROOT/scripts/calendar_notes" set 2026-12-05 'note after relocation' >/dev/null
output="$("$ROOT/scripts/calendar_notes" get)"
jq -e '."2026-12-04" == "note before relocation" and ."2026-12-05" == "note after relocation"' <<< "$output" >/dev/null
[[ ! -e "$XDG_DATA_HOME/quickshell-widgets/calendar-notes.json" ]] || {
  echo 'Calendar notes relocation unexpectedly recreated the default file' >&2; exit 1;
}

grep -Fxc 'run_test "$ROOT/tests/calendar/test_calendar_notes_reload.sh"' "$CHECK" | grep -qx 1 || {
  echo 'Calendar notes reload test must be registered exactly once' >&2; exit 1;
}
printf 'Calendar notes reload after storage relocation: OK\n'
