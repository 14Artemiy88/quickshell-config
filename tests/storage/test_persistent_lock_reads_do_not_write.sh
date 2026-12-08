#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
export HOME="$TMP/home"
export XDG_CONFIG_HOME="$HOME/config"
export XDG_DATA_HOME="$HOME/share"
export XDG_STATE_HOME="$HOME/state"
export XDG_CACHE_HOME="$HOME/cache"
export XDG_RUNTIME_DIR="$TMP/runtime"
export QS_PROJECT_DIR="$ROOT"
mkdir -p "$HOME" "$XDG_RUNTIME_DIR"
fail() { printf 'Persistent lock read paths: FAIL: %s\n' "$1" >&2; exit 1; }

# Calendar Marks used to truncate both its persistent flock file and its
# one-time migration marker on every read. Keep sentinel contents in each file
# and prove repeated reads leave them byte-for-byte unchanged.
MARKS_FILE="$XDG_DATA_HOME/quickshell-widgets/calendar-marks.json"
MARKS_DIR="${MARKS_FILE%/*}"
"$ROOT/scripts/calendar_marks" get >/dev/null
MARKS_LOCK="$MARKS_DIR/.calendar-marks.lock"
MARKS_MARKER="$MARKS_DIR/.migration-calendar-marks-v1"
printf 'lock-sentinel\n' > "$MARKS_LOCK"
printf 'migration-sentinel\n' > "$MARKS_MARKER"
"$ROOT/scripts/calendar_marks" get >/dev/null
[[ "$(<"$MARKS_LOCK")" == 'lock-sentinel' ]] || fail 'Calendar Marks get truncated its persistent lock file'
[[ "$(<"$MARKS_MARKER")" == 'migration-sentinel' ]] || fail 'Calendar Marks get rewrote its one-time migration marker'
"$ROOT/scripts/calendar_marks" get >/dev/null
[[ "$(<"$MARKS_LOCK")" == 'lock-sentinel' ]] || fail 'repeated Calendar Marks reads changed the lock file'
[[ "$(<"$MARKS_MARKER")" == 'migration-sentinel' ]] || fail 'repeated Calendar Marks reads changed the migration marker'

# The settings CLI acquires two persistent locks even for reads. Opening a
# lock must not truncate data left by another holder or update its contents.
"$ROOT/scripts/settings" get >/dev/null
CONFIG_DIR="$XDG_CONFIG_HOME/quickshell-widgets"
SETTINGS_LOCK="$CONFIG_DIR/.settings.lock"
PROFILES_LOCK="$CONFIG_DIR/.profiles.lock"
printf 'settings-lock-sentinel\n' > "$SETTINGS_LOCK"
printf 'profiles-lock-sentinel\n' > "$PROFILES_LOCK"
"$ROOT/scripts/settings" get >/dev/null
[[ "$(<"$SETTINGS_LOCK")" == 'settings-lock-sentinel' ]] || fail 'settings get truncated the settings lock'
[[ "$(<"$PROFILES_LOCK")" == 'profiles-lock-sentinel' ]] || fail 'settings get truncated the profiles lock'

# Verify the persistent write/lock paths use append-only flock descriptors and
# do not chmod an existing lock on every refresh. Runtime-only locks are also
# append-opened so their metadata is not churned unnecessarily.
grep -Fq 'exec 9>>"$lock_file"' "$ROOT/scripts/weather" || fail 'weather cache lock is not append-opened'
if grep -Fq 'chmod 600 "$lock_file"' "$ROOT/scripts/weather"; then fail 'weather cache lock is chmodded on every refresh'; fi
grep -Fq 'exec {registry_fd}>>"$registry_lock"' "$ROOT/scripts/storage_paths" || fail 'storage registry lock is not append-opened'
grep -Fq 'exec {data_lock_fd}>>"$old_lock"' "$ROOT/scripts/storage_paths" || fail 'storage source lock is not append-opened'
grep -Fq 'exec {target_lock_fd}>>"$target_lock"' "$ROOT/scripts/storage_paths" || fail 'storage target lock is not append-opened'
grep -Fq 'exec {settings_lock_fd}>>"$LOCK"' "$ROOT/scripts/settings" || fail 'settings lock is not append-opened'
grep -Fq 'exec {profiles_lock_fd}>>"$PROFILES_LOCK"' "$ROOT/scripts/settings" || fail 'profiles lock is not append-opened'
grep -Fq 'exec {lock_fd}>>"$LOCK"' "$ROOT/scripts/calendar_marks" || fail 'calendar marks lock is not append-opened'

printf 'Persistent lock reads do not truncate or rewrite lock/marker files: OK\n'
