#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
export QSW_TEST_ROOT="$ROOT"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
export HOME="$TMP/home"
export XDG_CONFIG_HOME="$TMP/config-home"
export XDG_DATA_HOME="$TMP/data-home"
export XDG_STATE_HOME="$TMP/state-home"
export XDG_CACHE_HOME="$TMP/cache-home"
export XDG_RUNTIME_DIR="$TMP/runtime"
mkdir -p "$HOME"

CONFIG="$XDG_CONFIG_HOME/quickshell-widgets"
DATA="$XDG_DATA_HOME/quickshell-widgets"
mkdir -p "$CONFIG" "$DATA"

# Settings data and the recovery copy move together and the new writer uses
# the selected location, including paths containing spaces.
"$ROOT/scripts/settings" set-json '{"probe":"settings-relocated","weatherToken":"keep-me","modules":{"time":true,"timer":true},"geometry":{}}' >/dev/null
SETTINGS_TARGET="$TMP/custom settings/settings.json"
result="$("$ROOT/scripts/storage_paths" set settings "$SETTINGS_TARGET")"
jq -e '.ok == true and (.path | endswith("/custom settings/settings.json"))' <<<"$result" >/dev/null
[[ "$("$ROOT/scripts/storage_paths" | jq -r '.entries[]|select(.id=="settings")|.path')" == "$SETTINGS_TARGET" ]]
"$ROOT/scripts/settings" get | jq -e '.probe == "settings-relocated" and .weatherToken == "keep-me"' >/dev/null
[[ -f "$TMP/custom settings/.settings.json.bak" ]]
compgen -G "$CONFIG/settings.json.qsw-backup-*" >/dev/null
"$ROOT/scripts/settings" token "updated-after-move"
"$ROOT/scripts/settings" get | jq -e '.weatherToken == "updated-after-move"' >/dev/null

# The profile catalog has its own configurable path, independent of settings.json.
"$ROOT/scripts/settings" set-json-ui '{"profiles":{"Work":{"fontSize":15}},"activeProfile":"Work","profileOverrides":{"fontSize":17},"weatherToken":"updated-after-move"}' updated-after-move >/dev/null
PROFILES_SOURCE="$CONFIG/profiles.json"
PROFILES_TARGET="$TMP/custom profiles/profiles.json"
"$ROOT/scripts/storage_paths" set profiles "$PROFILES_TARGET" | jq -e '.ok == true and (.path | endswith("/custom profiles/profiles.json"))' >/dev/null
[[ "$($ROOT/scripts/storage_paths 2>/dev/null | jq -r '.entries[]|select(.id=="profiles")|.path')" == "$PROFILES_TARGET" ]]
"$ROOT/scripts/settings" get | jq -e '.profiles.Work.fontSize == 15 and .activeProfile == "Work" and .profileOverrides.fontSize == 17' >/dev/null
[[ -f "$TMP/custom profiles/.profiles.json.bak" ]]
compgen -G "$PROFILES_SOURCE.qsw-backup-*" >/dev/null
"$ROOT/scripts/settings" set-json-ui '{"profiles":{"Work":{"fontSize":19}},"activeProfile":"Work","profileOverrides":{"fontSize":18},"weatherToken":"updated-after-move"}' updated-after-move >/dev/null
jq -e '.Work.fontSize == 19' "$PROFILES_TARGET" >/dev/null

# Reconnect an existing custom calendar file when its registry pointer was
# lost. Adoption must never overwrite the selected file; the previous active
# file is kept as a dated rollback copy.
NOTES_SOURCE="$DATA/calendar-notes.json"
"$ROOT/scripts/calendar_notes" set 2026-10-24 "preserve this note"
EXISTING="$TMP/existing/calendar-notes.json"
mkdir -p "$(dirname "$EXISTING")"
printf '{"foreign":"keep existing custom notes"}\n' > "$EXISTING"
"$ROOT/scripts/storage_paths" set calendarNotes "$EXISTING" > "$TMP/adopt.json"
jq -e '.ok == true and (.message | contains("подключён без перезаписи"))' "$TMP/adopt.json" >/dev/null
jq -e '.foreign == "keep existing custom notes"' "$EXISTING" >/dev/null
[[ "$("$ROOT/scripts/storage_paths" | jq -r '.entries[]|select(.id=="calendarNotes")|.path')" == "$EXISTING" ]]
compgen -G "$NOTES_SOURCE.qsw-backup-*" >/dev/null

# Simulate a lost registry entry after the application has returned to its
# default location. Re-selecting the existing custom file must reactivate it,
# without replacing its contents, while preserving the fallback file too.
registry="$CONFIG/.storage-paths.conf"
registry_tmp="$TMP/storage-paths-no-notes.conf"
grep -v '^calendarNotes=' "$registry" > "$registry_tmp" || true
mv "$registry_tmp" "$registry"
printf '{broken fallback data; keep as rollback\n' > "$NOTES_SOURCE"
"$ROOT/scripts/storage_paths" set calendarNotes "$EXISTING" > "$TMP/readopt.json"
jq -e '.ok == true and (.message | contains("подключён без перезаписи"))' "$TMP/readopt.json" >/dev/null
jq -e '.foreign == "keep existing custom notes"' "$EXISTING" >/dev/null
compgen -G "$NOTES_SOURCE.qsw-backup-*" >/dev/null
backup_initial_found=0
backup_fallback_found=0
while IFS= read -r backup_file; do
    jq -e '.["2026-10-24"] == "preserve this note"' "$backup_file" >/dev/null 2>&1 && backup_initial_found=1
    grep -Fq '{broken fallback data; keep as rollback' "$backup_file" && backup_fallback_found=1
done < <(compgen -G "$NOTES_SOURCE.qsw-backup-*")
[[ "$backup_initial_found" == 1 && "$backup_fallback_found" == 1 ]] || {
    echo 'previous default notes files were not preserved as rollback copies' >&2
    exit 1
}
"$ROOT/scripts/calendar_notes" get | jq -e '.foreign == "keep existing custom notes"' >/dev/null

# Invalid existing JSON is rejected without changing either active path or data.
INVALID_EXISTING="$TMP/invalid-existing/calendar-notes.json"
mkdir -p "$(dirname "$INVALID_EXISTING")"
printf '{broken json\n' > "$INVALID_EXISTING"
if "$ROOT/scripts/storage_paths" set calendarNotes "$INVALID_EXISTING" > "$TMP/invalid-existing.json"; then
    echo 'invalid existing custom file should have been rejected' >&2
    exit 1
fi
[[ "$("$ROOT/scripts/storage_paths" | jq -r '.entries[]|select(.id=="calendarNotes")|.path')" == "$EXISTING" ]]

# Notes and marks preserve existing entries and all subsequent writes use the
# new file. Their previous locations remain as dated rollback copies.
NOTES_TARGET="$TMP/custom notes/calendar-notes.json"
"$ROOT/scripts/storage_paths" set calendarNotes "$NOTES_TARGET" | jq -e '.ok == true' >/dev/null
"$ROOT/scripts/calendar_notes" get | jq -e '.foreign == "keep existing custom notes"' >/dev/null
"$ROOT/scripts/calendar_notes" set 2026-10-25 "new path write"
"$ROOT/scripts/calendar_notes" get | jq -e '.["2026-10-25"] == "new path write"' >/dev/null
compgen -G "$NOTES_SOURCE.qsw-backup-*" >/dev/null

"$ROOT/scripts/calendar_marks" set 2026-10-24 true
MARKS_SOURCE="$DATA/calendar-marks.json"
MARKS_TARGET="$TMP/custom marks/calendar-marks.json"
"$ROOT/scripts/storage_paths" set calendarMarks "$MARKS_TARGET" | jq -e '.ok == true' >/dev/null
"$ROOT/scripts/calendar_marks" get | jq -e '.["2026-10-24"] == true' >/dev/null
"$ROOT/scripts/calendar_marks" set 2026-10-25 true
"$ROOT/scripts/calendar_marks" get | jq -e '.["2026-10-25"] == true' >/dev/null
compgen -G "$MARKS_SOURCE.qsw-backup-*" >/dev/null

# The same recovery behavior applies to calendar marks, using its own lock and
# preserving both the selected custom file and the fallback source.
marks_registry_tmp="$TMP/storage-paths-no-marks.conf"
grep -v '^calendarMarks=' "$CONFIG/.storage-paths.conf" > "$marks_registry_tmp" || true
mv "$marks_registry_tmp" "$CONFIG/.storage-paths.conf"
printf '{"fallback":true}\n' > "$MARKS_SOURCE"
"$ROOT/scripts/storage_paths" set calendarMarks "$MARKS_TARGET" > "$TMP/adopt-marks.json"
jq -e '.ok == true and (.message | contains("подключён без перезаписи"))' "$TMP/adopt-marks.json" >/dev/null
"$ROOT/scripts/calendar_marks" get | jq -e '.["2026-10-24"] == true and .["2026-10-25"] == true' >/dev/null
compgen -G "$MARKS_SOURCE.qsw-backup-*" >/dev/null

# Invalid JSON refuses the migration without deleting the source or publishing
# a partial target.
printf '{not valid json\n' > "$MARKS_TARGET"
BAD_TARGET="$TMP/invalid-source/calendar-marks.json"
if "$ROOT/scripts/storage_paths" set calendarMarks "$BAD_TARGET" > "$TMP/invalid-source.json"; then
    echo 'invalid JSON source should have been rejected' >&2
    exit 1
fi
[[ -f "$MARKS_TARGET" && ! -e "$BAD_TARGET" ]]
[[ "$("$ROOT/scripts/storage_paths" | jq -r '.entries[]|select(.id=="calendarMarks")|.path')" == "$MARKS_TARGET" ]]

# The writer processes must re-read the registry after obtaining their old
# file lock; otherwise an operation queued during migration could write to the
# rollback path instead of the selected active file.
source "$ROOT/tests/lib/assertions.sh"
qsw_assert_contains "$ROOT/scripts/settings" "qs_refresh_storage_file_paths" "settings writer path refresh"
qsw_assert_before "$ROOT/scripts/settings" 'flock -x "$settings_lock_fd"' "qs_refresh_storage_file_paths" "settings path refresh must happen under lock"
qsw_assert_contains "$ROOT/scripts/calendar_notes" "qs_refresh_storage_file_paths" "calendar notes writer path refresh"
qsw_assert_contains "$ROOT/scripts/calendar_marks" "qs_refresh_storage_file_paths" "calendar marks writer path refresh"
qsw_assert_before "$ROOT/scripts/storage_paths" 'flock -x "$registry_fd"' 'qs_refresh_storage_file_paths' \
    "storage path registry refresh must happen after acquiring the registry lock"
qsw_assert_before "$ROOT/scripts/storage_paths" 'flock -x "$data_lock_fd"' 'flock -x "$target_lock_fd"' \
    "storage relocation must lock the current file before an existing target"
# Paths must remain absolute and keep the canonical filename.
if "$ROOT/scripts/storage_paths" set calendarMarks 'relative/calendar-marks.json' > "$TMP/relative.json"; then
    echo 'relative target should have been rejected' >&2
    exit 1
fi
if "$ROOT/scripts/storage_paths" set calendarMarks "$TMP/not-the-right-name.json" > "$TMP/basename.json"; then
    echo 'incorrect filename should have been rejected' >&2
    exit 1
fi

# Moving settings back to its default path removes that per-file override.
"$ROOT/scripts/storage_paths" set settings "$CONFIG/settings.json" | jq -e '.ok == true' >/dev/null
[[ "$("$ROOT/scripts/storage_paths" | jq -r '.entries[]|select(.id=="settings")|.path')" == "$CONFIG/settings.json" ]]
[[ "$("$ROOT/scripts/storage_paths" | jq -r '.entries[]|select(.id=="calendarNotes")|.path')" == "$NOTES_TARGET" ]]
[[ "$("$ROOT/scripts/storage_paths" | jq -r '.entries[]|select(.id=="calendarMarks")|.path')" == "$MARKS_TARGET" ]]
"$ROOT/scripts/settings" get | jq -e '.weatherToken == "updated-after-move"' >/dev/null

printf 'storage paths safe relocation: OK\n'
