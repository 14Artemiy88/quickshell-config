#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

# High-frequency telemetry/state snapshots must stay in the per-session runtime
# area rather than writing on every sample to persistent XDG data directories.
qsw_assert_contains "$ROOT/scripts/cpu_graph_daemon" 'STATE="${CPU_GRAPH_STATE:-${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/desktop-shell-cpu-graph}"' \
    'one-second CPU graph snapshots remain in the runtime directory'
qsw_assert_contains "$ROOT/scripts/system_monitor" 'STATE_NET="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/desktop-shell-net"' \
    'network baseline remains in the runtime directory'
qsw_assert_contains "$ROOT/scripts/timer.d/common.sh" 'TIMER_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/timer"' \
    'one-second timer daemon state remains in the runtime directory'
qsw_assert_contains "$ROOT/scripts/player.d/common.sh" 'declare -r IMG_PATH="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/desktop-shell-player"' \
    'frequently polled player snapshots and MPRIS artwork remain in the runtime directory'
qsw_assert_contains "$ROOT/scripts/system_monitor.d/top_apps.sh" 'local runtime_dir="${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}"' \
    'Top Apps process snapshots remain runtime/temp-only'

# Persistent refreshable caches are bounded by explicit TTLs; user content is
# written only by edits/actions, and notification history is intentionally RAM-only.
qsw_assert_contains "$ROOT/scripts/weather.d/common.sh" '_weather_normalize_duration "${WEATHER_CACHE_TTL:-600}" 600' \
    'weather cache refresh is bounded by the ten-minute default TTL'
qsw_assert_contains "$ROOT/scripts/mopidy/player_backend.sh" 'cache_dir="$QS_CACHE_DIR/mopidy-covers"' \
    'Mopidy artwork is cached persistently rather than rewritten as a polling snapshot'
qsw_assert_contains "$ROOT/components/notifications/Notifications.qml" 'root.notificationHistory = NotificationHistory.upsertEntries' \
    'notification history is held in the in-memory model'
qsw_assert_contains "$ROOT/components/Dashboard.qml" 'только в памяти' \
    'notification history remains explicitly documented as memory-only'
qsw_assert_contains "$ROOT/scripts/calendar_notes" '  set)' \
    'calendar notes use an explicit edit command rather than a polling writer'

# UI snapshots are coalesced and no-op snapshots must avoid profile/token churn.
qsw_assert_contains "$ROOT/js/settings/SettingsPersistence.js" 'owner.pendingWriteRequested = true' \
    'in-flight UI save requests are coalesced'
qsw_assert_contains "$ROOT/scripts/settings" 'json_file_matches "$PROFILES" "$incoming_profiles"' \
    'unchanged profile catalogs are not republished on ordinary settings saves'
qsw_assert_contains "$ROOT/scripts/settings" '(.weatherToken | type) == "string" and .weatherToken == $token' \
    'unchanged machine-local secrets are not rewritten on ordinary settings saves'
qsw_assert_contains "$ROOT/scripts/settings" 'if json_file_matches "$CFG" "$json"; then' \
    'semantically unchanged settings snapshots skip disk commits'
qsw_assert_contains "$ROOT/scripts/mopidy/mixer.sh" '[[ "$current" == "$value" ]] && return 0' \
    'unchanged Mopidy restore volume does not rewrite its persistent state file'

# Read-only paths must not turn flock/migration metadata into persistent writes.
qsw_assert_contains "$ROOT/scripts/calendar_marks" 'exec {lock_fd}>>"$LOCK"' \
    'Calendar Marks reads acquire their lock without truncating its persistent file'
qsw_assert_contains "$ROOT/scripts/calendar_marks" 'if (set -o noclobber; : > "$marker")' \
    'Calendar Marks migration marker is created only once'
qsw_assert_contains "$ROOT/scripts/weather" 'exec 9>>"$lock_file"' \
    'weather cache locks are append-opened rather than truncated on a refresh'
qsw_assert_not_contains "$ROOT/scripts/weather" 'chmod 600 "$lock_file"' \
    'weather cache lock permissions are not rewritten on every refresh'

printf 'Persistent write cadence audit: OK\n'
