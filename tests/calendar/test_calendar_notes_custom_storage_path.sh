#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
export HOME="$TMP/home" XDG_CONFIG_HOME="$TMP/config" XDG_DATA_HOME="$TMP/data"
export XDG_STATE_HOME="$TMP/state" XDG_CACHE_HOME="$TMP/cache" XDG_RUNTIME_DIR="$TMP/runtime"
export QS_PROJECT_DIR="$ROOT"
mkdir -p "$HOME" "$XDG_CONFIG_HOME/quickshell-widgets" "$TMP/custom-notes"
CUSTOM_FILE="$TMP/custom-notes/calendar-notes.json"
printf '{"2026-12-03":"stored outside the default data directory"}\n' > "$CUSTOM_FILE"
printf 'calendarNotes=%s\n' "$CUSTOM_FILE" > "$XDG_CONFIG_HOME/quickshell-widgets/.storage-paths.conf"
output="$("$ROOT/scripts/calendar_notes" get)"
jq -e --arg expected 'stored outside the default data directory' '."2026-12-03" == $expected' <<< "$output" >/dev/null || {
    echo 'calendar_notes get ignored the configured storage-path registry' >&2; exit 1;
}
[[ ! -e "$XDG_DATA_HOME/quickshell-widgets/calendar-notes.json" ]] || {
    echo 'calendar_notes unexpectedly initialized a second default notes file' >&2; exit 1;
}
LOCK_FILE="$TMP/custom-notes/.calendar-notes.lock"
MARKER_FILE="$TMP/custom-notes/.migration-calendar-notes-v1"
[[ -f "$LOCK_FILE" && -f "$MARKER_FILE" ]] || { echo "calendar_notes lock or migration marker was not initialized" >&2; exit 1; }
lock_before="$(stat -c %y -- "$LOCK_FILE")"
marker_before="$(stat -c %y -- "$MARKER_FILE")"
sleep 0.02
"$ROOT/scripts/calendar_notes" get >/dev/null
[[ "$(stat -c %y -- "$LOCK_FILE")" == "$lock_before" ]] || { echo "read-only calendar_notes get rewrote its lock file" >&2; exit 1; }
[[ "$(stat -c %y -- "$MARKER_FILE")" == "$marker_before" ]] || { echo "read-only calendar_notes get rewrote its migration marker" >&2; exit 1; }
echo 'Calendar notes custom storage path: PASS'
